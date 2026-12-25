import 'package:logger/logger.dart';

import '../models/activity_result.dart';
import '../models/round_data.dart';
import 'api_service.dart';
import 'db/database_service.dart';

/// Evaluación de cribados con el modelo ML + persistencia local.
///
/// Única ruta por la que un cribado llega al modelo: construye el payload
/// con los datos demográficos REALES del perfil del niño (género e idiomas
/// son features del modelo), guarda el [ActivityResult] en la BD local y
/// limpia el registro pendiente. La usan la pantalla de resultados (flujo
/// normal) y la recuperación automática de cribados offline.
class ScreeningEvaluationService {
  ScreeningEvaluationService({
    required ApiService apiService,
    DatabaseService? databaseService,
  }) : _api = apiService,
       _db = databaseService ?? DatabaseService();

  final ApiService _api;
  final DatabaseService _db;
  final _logger = Logger();

  /// Evalúa [result] con el modelo, guarda el resultado localmente y, si
  /// todo tiene éxito, elimina el cribado pendiente [pendingId].
  ///
  /// Lanza [ApiException] (u otra excepción) si la evaluación falla: en ese
  /// caso el pendiente NO se toca y podrá reintentarse más tarde.
  Future<ActivityResult> evaluateAndSave({
    required String userId,
    required String childId,
    required ActivityRoundResult result,
    String? pendingId,
  }) async {
    final child = await _db.getChildById(childId);
    if (child == null || child.tutorId != userId) {
      throw const ApiException(
        'No se encontró el perfil del niño de esta cuenta.',
      );
    }

    final tutor = await _db.getUserById(child.tutorId);

    // Demografía real del niño: estas cuatro son features del modelo ML.
    final userData = {
      'gender': child.gender,
      'age': child.age,
      'native_lang': child.nativeLang,
      'other_lang': child.otherLang,
    };

    final response = await _api.evaluateAllActivities(
      userData: userData,
      completedActivities: [result],
      userId: child.tutorId,
      childId: child.id,
      userName: tutor?.name ?? 'Usuario Desconocido',
      childName: child.name,
      clientResultId: pendingId,
    );

    // El backend ya envía probability/confidence en porcentaje (0-100).
    final mlResult = ActivityResult(
      activityId: result.activityId,
      activityName: result.activityName,
      timestamp: DateTime.now(),
      result: response['result'],
      probability: (response['probability'] as num).toDouble(),
      confidence: (response['confidence'] as num).toDouble(),
      details: {
        'server_result_id': response['id'],
        'risk_level': response['risk_level'],
        'recommendation': response['recommendation'],
        'model_version': response['model']?['version'],
        'activities_processed': response['details']['activities_processed'],
        'total_rounds': response['details']['total_rounds'],
        'global_accuracy': response['details']['global_accuracy'],
        'rounds': result.rounds
            .map(
              (round) => {
                'roundNumber': round.roundNumber,
                'clicks': round.clicks,
                'hits': round.hits,
                'misses': round.misses,
                'score': round.score,
                'accuracy': round.accuracy,
                'missrate': round.missrate,
                // Dataset propio para reentrenamiento futuro: el modelo
                // actual no lo usa, pero se conserva desde ya.
                'avgReactionMs': round.avgReactionMs,
              },
            )
            .toList(),
        'totalClicks': result.totalClicks,
        'totalHits': result.totalHits,
        'totalMisses': result.totalMisses,
        'averageAccuracy': result.averageAccuracy,
      },
      duration: result.totalDuration,
    );

    final saved = await _db.saveActivityResult(
      userId: userId,
      childId: childId,
      result: mlResult,
    );
    if (!saved) {
      throw Exception('No se pudo guardar el resultado evaluado');
    }

    if (pendingId != null) {
      await _db.deletePendingScreening(pendingId);
    }

    return mlResult;
  }

  /// Re-evalúa todos los cribados pendientes (guardados offline).
  ///
  /// Devuelve cuántos se recuperaron con éxito. Los que fallen quedan en la
  /// cola para el siguiente intento.
  Future<int> recoverPending({String? userId}) async {
    final pending = await _db.getPendingScreenings(userId: userId);
    if (pending.isEmpty) return 0;

    _logger.i('Recuperando ${pending.length} cribado(s) pendiente(s)...');

    var recovered = 0;
    for (final item in pending) {
      try {
        await evaluateAndSave(
          userId: item.userId,
          childId: item.childId,
          result: item.result,
          pendingId: item.id,
        );
        recovered++;
      } catch (e) {
        _logger.w('Cribado pendiente ${item.id} sigue sin evaluarse: $e');
      }
    }

    _logger.i('Cribados recuperados: $recovered/${pending.length}');
    return recovered;
  }
}
