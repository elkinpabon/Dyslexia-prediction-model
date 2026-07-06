import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:logger/logger.dart';

import '../../core/constants/app_constants.dart';
import '../models/round_data.dart';

/// Error de la API con mensaje apto para mostrar al usuario.
class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

/// Servicio de comunicación con el backend Flask.
///
/// Superficie mínima y alineada con la API real:
/// - checkHealth / getModelInfo
/// - evaluateAllActivities (POST /activities/rounds/evaluate)
/// - syncUserToBackend / syncChildToBackend
class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  ApiService._internal();

  final _logger = Logger();
  bool _isConnected = false;

  bool get isConnected => _isConnected;

  /// Verificar estado del servidor y del modelo.
  Future<bool> checkHealth() async {
    try {
      final response = await http
          .get(Uri.parse('${AppConstants.apiBaseUrl}/health'))
          .timeout(const Duration(seconds: 3));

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
          .get(Uri.parse('${AppConstants.apiBaseUrl}/model/info'))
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
  }) async {
    final requestData = {
      'userId': userId ?? 'user_${DateTime.now().millisecondsSinceEpoch}',
      'childId': childId,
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
      response = await http
          .post(
            Uri.parse('${AppConstants.apiBaseUrl}/activities/rounds/evaluate'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(requestData),
          )
          .timeout(AppConstants.apiTimeout);
    } catch (e) {
      _logger.e('Error de red evaluando actividades: $e');
      throw const ApiException(
        'No se pudo conectar con el servidor de evaluación. '
        'Verifica la conexión e inténtalo de nuevo.',
      );
    }

    final Map<String, dynamic>? body = _tryDecode(response.body);

    if (response.statusCode == 200 && body?['data'] != null) {
      _logger.i('Evaluación completada: ${body!['data']['risk_level']}');
      return body['data'] as Map<String, dynamic>;
    }

    final serverMessage = body?['message'] as String?;
    _logger.e(
      'Error del servidor (${response.statusCode}): '
      '${serverMessage ?? response.body}',
    );
    throw ApiException(
      serverMessage ?? 'Error del servidor al evaluar (${response.statusCode})',
      statusCode: response.statusCode,
    );
  }

  Map<String, dynamic>? _tryDecode(String source) {
    try {
      final decoded = jsonDecode(source);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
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
            headers: {'Content-Type': 'application/json'},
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

  /// Sincronizar nuevo niño con el backend.
  Future<bool> syncChildToBackend({
    required String childId,
    required String tutorId,
    required String childName,
    required int childAge,
  }) async {
    try {
      _logger.i('Sincronizando niño al backend: $childName');

      final childData = {
        'id': childId,
        'user_id': tutorId,
        'name': childName,
        'age': childAge,
        'gender': 'Male',
      };

      final response = await http
          .post(
            Uri.parse('${AppConstants.apiBaseUrl}/children'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(childData),
          )
          .timeout(AppConstants.apiTimeout);

      final ok = response.statusCode == 200 || response.statusCode == 201;
      if (ok) {
        _logger.i('Niño sincronizado correctamente al backend');
      } else {
        _logger.w(
          'Error al sincronizar niño: '
          '${response.statusCode} - ${response.body}',
        );
      }
      return ok;
    } catch (e) {
      _logger.e('Error sincronizando niño al backend: $e');
      return false;
    }
  }
}
