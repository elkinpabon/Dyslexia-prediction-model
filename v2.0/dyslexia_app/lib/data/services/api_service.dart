import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:logger/logger.dart';

import '../../core/constants/app_constants.dart';
import '../models/round_data.dart';
import 'auth/mobile_api_client.dart';
import 'auth/account_repository.dart';
import 'api_exception.dart';
export 'api_exception.dart';

/// Error de la API con mensaje apto para mostrar al usuario.
/// Servicio de comunicación con el backend Flask.
///
/// Superficie mínima y alineada con la API real:
/// - checkHealth / getModelInfo
/// - evaluateAllActivities (POST /activities/rounds/evaluate)
/// - syncUserToBackend
class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  ApiService._internal();

  final _logger = Logger();
  bool _isConnected = false;

  /// Cabeceras comunes: tipo de contenido + clave de API compartida.
  static const Map<String, String> _headers = {
    'Content-Type': 'application/json',
    'X-Api-Key': AppConstants.apiKey,
  };

  bool get isConnected => _isConnected;

  /// Verificar estado del servidor y del modelo.
  ///
  /// Sirve también para despertarlo: mientras arranca, la puerta de enlace
  /// puede responder 502/503/504, y entonces se vuelve a preguntar.
  Future<bool> checkHealth() async {
    try {
      late http.Response response;
      for (var attempt = 0; attempt < 4; attempt++) {
        if (attempt > 0) await Future<void>.delayed(const Duration(seconds: 3));
        response = await http
            .get(
              Uri.parse('${AppConstants.apiBaseUrl}/health'),
              headers: _headers,
            )
            .timeout(AppConstants.apiTimeout);
        if (!const {502, 503, 504}.contains(response.statusCode)) break;
      }

      _isConnected = response.statusCode == 200;
      _logger.i('Backend health check: $_isConnected');
      return _isConnected;
    } catch (e) {
      _logger.e('Error checking backend health: $e');
      _isConnected = false;
      return false;
    }
  }

  /// Model card del modelo ML en producción.
  Future<Map<String, dynamic>?> getModelInfo() async {
    try {
      final response = await http
          .get(
            Uri.parse('${AppConstants.apiBaseUrl}/model/info'),
            headers: _headers,
          )
          .timeout(AppConstants.apiTimeout);

      if (response.statusCode == 200) {
        return jsonDecode(response.body)['data'] as Map<String, dynamic>?;
      }
      return null;
    } catch (e) {
      _logger.e('Error fetching model info: $e');
      return null;
    }
  }

  /// Evaluar las actividades completadas con el modelo ML.
  ///
  /// Envía las rondas al endpoint /activities/rounds/evaluate y devuelve el
  /// `data` de la respuesta: result (SÍ/NO), probability y confidence en %,
  /// risk_level (Bajo/Medio/Alto), recommendation y metadata del modelo.
  ///
  /// Lanza [ApiException] con un mensaje mostrable si el servidor rechaza el
  /// payload o no está disponible.
  Future<Map<String, dynamic>> evaluateAllActivities({
    required Map<String, dynamic> userData,
    required List<ActivityRoundResult> completedActivities,
    String? userId,
    String? childId,
    String? userName,
    String? childName,
    String? clientResultId,
  }) async {
    final remoteChildId = childId == null
        ? null
        : await AccountRepository().ensureChildSynced(childId);
    if (childId != null && remoteChildId == null) {
      throw const ApiException(
        'Sincroniza el perfil del niño antes de enviar la evaluación.',
      );
    }
    final requestData = {
      // Identifica esta prueba: si se reenvía, el servidor devuelve el
      // resultado que ya guardó en lugar de crear otro.
      if (clientResultId != null) 'clientResultId': clientResultId,
      'userId': userId ?? 'user_${DateTime.now().millisecondsSinceEpoch}',
      'childId': remoteChildId,
      'userName': userName ?? 'Usuario Tablet',
      'childName': childName ?? 'Niño',
      'childAge': userData['age'] ?? 8,
      'user': {
        'gender': userData['gender'] ?? 'Male',
        'age': userData['age'] ?? 8,
        'native_lang': userData['native_lang'] ?? true,
        'other_lang': userData['other_lang'] ?? false,
      },
      'activities': completedActivities.map((activity) {
        return {
          'name': activity.activityId,
          'rounds': activity.rounds.map((round) {
            return {
              'clicks': round.clicks,
              'hits': round.hits,
              'misses': round.misses,
              'score': round.score,
              'accuracy': round.accuracy,
              'missrate': round.missrate,
            };
          }).toList(),
        };
      }).toList(),
    };

    _logger.i(
      'Evaluando ${completedActivities.length} actividades con el modelo...',
    );

    late final http.Response response;
    try {
      response = await MobileApiClient().request(
        'POST',
        '/activities/rounds/evaluate',
        data: requestData,
      );
    } on ApiException {
      rethrow;
    } catch (e) {
      _logger.e('Error de red evaluando actividades: $e');
      throw const ApiException(
        'No se pudo conectar con el servidor de evaluación. '
        'Verifica la conexión e inténtalo de nuevo.',
      );
    }

    final data = MobileApiClient.decode(response);
    if (data is Map<String, dynamic>) {
      return data;
    }
    throw const ApiException(
      'No se pudo leer el resultado de la evaluación. Inténtalo de nuevo.',
    );
  }

  /// Sincronizar nuevo usuario (tutor) con el backend.
  Future<bool> syncUserToBackend({
    required String userId,
    required String userName,
    required int age,
  }) async {
    try {
      _logger.i('Sincronizando usuario al backend: $userName');

      final userData = {
        'id': userId,
        'name': userName,
        'age': age,
        'gender': 'Male',
        'native_lang': true,
        'other_lang': false,
      };

      final response = await http
          .post(
            Uri.parse('${AppConstants.apiBaseUrl}/users'),
            headers: _headers,
            body: jsonEncode(userData),
          )
          .timeout(AppConstants.apiTimeout);

      final ok = response.statusCode == 200 || response.statusCode == 201;
      if (ok) {
        _logger.i('Usuario sincronizado correctamente al backend');
      } else {
        _logger.w('Error al sincronizar usuario: ${response.statusCode}');
      }
      return ok;
    } catch (e) {
      _logger.e('Error sincronizando usuario al backend: $e');
      return false;
    }
  }
}
