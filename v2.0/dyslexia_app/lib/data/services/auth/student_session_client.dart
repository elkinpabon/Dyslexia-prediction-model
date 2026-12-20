import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/constants/app_constants.dart';
import '../api_exception.dart';
import 'mobile_api_client.dart';
import 'secure_session_store.dart';

/// Credencial separada: nunca se envía como token de una cuenta adulta.
class StudentSessionClient {
  StudentSessionClient({http.Client? client, SessionTokenStore? store})
    : _http = client ?? http.Client(),
      _store = store ?? SecureSessionStore(key: 'student_session_v1');

  static final shared = StudentSessionClient();
  final http.Client _http;
  final SessionTokenStore _store;
  String? _token;
  String? get token => _token;

  Future<void> restore() async => _token = await _store.read();

  Future<Map<String, dynamic>> redeem(String code) async {
    final data = await json('POST', '/access', data: {'code': code});
    final token = data['token'] as String;
    await _store.write(token);
    _token = token;
    return data;
  }

  Future<void> clear() async {
    _token = null;
    await _store.clear();
  }

  Future<http.Response> request(
    String method,
    String path, {
    Map<String, dynamic>? data,
  }) async {
    final request =
        http.Request(method, Uri.parse('${AppConstants.apiBaseUrl}$path'))
          ..headers.addAll({
            'Content-Type': 'application/json',
            'X-Api-Key': AppConstants.apiKey,
            if (_token != null && path != '/student/access')
              'Authorization': 'Student $_token',
          });
    if (data != null) request.body = jsonEncode(data);
    try {
      return await _http
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 40));
    } on TimeoutException {
      throw const ApiException(
        'El servicio tardó en responder. Intenta de nuevo.',
      );
    } on http.ClientException {
      throw const ApiException('Comprueba la conexión e inténtalo de nuevo.');
    }
  }

  Future<Map<String, dynamic>> json(
    String method,
    String path, {
    Map<String, dynamic>? data,
  }) async {
    final response = await request(method, '/student$path', data: data);
    return Map<String, dynamic>.from(MobileApiClient.decode(response) as Map);
  }
}
