import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../core/constants/app_constants.dart';
import '../api_exception.dart';
import 'secure_session_store.dart';
import 'session_tokens.dart';

/// Cliente autenticado compartido. Nunca registra tokens ni contraseñas.
class MobileApiClient {
  static final MobileApiClient _instance = MobileApiClient._();
  factory MobileApiClient() => _instance;
  MobileApiClient._() : _http = http.Client(), _store = SecureSessionStore();
  MobileApiClient.forTesting({
    required http.Client client,
    required SessionTokenStore store,
  }) : _http = client,
       _store = store;

  static final ValueNotifier<int> sessionExpired = ValueNotifier(0);
  final http.Client _http;
  final SessionTokenStore _store;
  SessionTokens? _session;
  Future<void>? _initializing;
  Future<void>? _refreshing;
  bool _initialized = false;
  Future<void> _writes = Future.value();

  Future<void> _persist(Future<void> Function() operation) {
    final work = _writes.then((_) => operation());
    _writes = work.catchError((Object _) {});
    return work;
  }

  bool get hasSession =>
      _session != null && _session!.refreshExpiresAt.isAfter(DateTime.now());
  String? get userId => hasSession ? _session!.userId : null;

  Future<void> initialize() async {
    if (_initialized) return;
    if (_initializing != null) return _initializing;
    final work = _load();
    _initializing = work;
    try {
      await work;
    } finally {
      _initializing = null;
    }
  }

  Future<void> _load() async {
    final raw = await _store.read();
    if (raw != null) {
      try {
        _session = SessionTokens.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
      } catch (_) {
        await _store.clear();
      }
    }
    if (_session != null && !hasSession) {
      _session = null;
      await _store.clear();
    }
    _initialized = true;
  }

  Future<void> acceptSession(Map<String, dynamic> data) async {
    final next = SessionTokens.fromJson(data);
    _session = next;
    await _persist(() => _store.write(jsonEncode(next.toJson())));
    _initialized = true;
  }

  Future<void> clearSession({bool expired = false}) async {
    _session = null;
    try {
      await _persist(_store.clear);
    } finally {
      if (expired && _session == null) sessionExpired.value++;
    }
  }

  Future<http.Response> _send(
    String method,
    String path,
    Map<String, dynamic>? data,
    String? token,
  ) async {
    final request =
        http.Request(method, Uri.parse('${AppConstants.apiBaseUrl}$path'))
          ..headers.addAll({
            'Content-Type': 'application/json',
            'X-Api-Key': AppConstants.apiKey,
          });
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    if (data != null) request.body = jsonEncode(data);
    try {
      return await _http
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 35));
    } on TimeoutException {
      throw const ApiException(
        'El servidor tardó demasiado en responder. Inténtalo de nuevo.',
      );
    } on http.ClientException {
      throw const ApiException(
        'No se pudo conectar con el servidor. Comprueba la conexión.',
      );
    }
  }

  static dynamic decode(http.Response response) {
    Map<String, dynamic>? value;
    try {
      value =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {}
    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        value?['success'] != true) {
      throw ApiException(
        response.statusCode >= 500
            ? 'El servicio no está disponible en este momento. Inténtalo de nuevo.'
            : switch (value?['message']) {
                final String message => message,
                _ => 'No se pudo completar la solicitud.',
              },
        statusCode: response.statusCode,
        errorCode: switch (value?['error_code']) {
          final String code => code,
          _ => null,
        },
      );
    }
    return value?['data'];
  }

  Future<dynamic> publicJson(
    String method,
    String path,
    Map<String, dynamic> data,
  ) async => decode(await _send(method, path, data, null));

  Future<void> _refresh() async {
    if (_refreshing != null) return _refreshing;
    final work = _renew();
    _refreshing = work;
    try {
      await work;
    } finally {
      _refreshing = null;
    }
  }

  Future<void> _renew() async {
    final current = _session;
    if (current == null) {
      throw const ApiException(
        'Inicia sesión para continuar.',
        statusCode: 401,
      );
    }
    final response = await _send('POST', '/auth/refresh', {
      'refresh_token': current.refreshToken,
    }, null);
    if (!identical(_session, current)) return;
    if (response.statusCode == 401) {
      await clearSession(expired: true);
      throw const ApiException(
        'La sesión ha expirado. Inicia sesión de nuevo.',
        statusCode: 401,
      );
    }
    await acceptSession(decode(response) as Map<String, dynamic>);
  }

  Future<http.Response> request(
    String method,
    String path, {
    Map<String, dynamic>? data,
  }) async {
    await initialize();
    if (!hasSession) {
      if (_session != null) await clearSession(expired: true);
      throw const ApiException(
        'Inicia sesión para continuar.',
        statusCode: 401,
      );
    }
    final owner = _session!.userId;
    if (_session!.accessExpiresAt.isBefore(
      DateTime.now().add(const Duration(seconds: 10)),
    )) {
      await _refresh();
    }
    if (_session == null) {
      throw const ApiException('Inicia sesión de nuevo.', statusCode: 401);
    }
    if (_session!.userId != owner) {
      throw const ApiException(
        'La cuenta activa cambió. Repite la operación.',
        statusCode: 401,
      );
    }
    final sentToken = _session!.accessToken;
    var response = await _send(method, path, data, sentToken);
    if (response.statusCode == 401) {
      if (_session == null || _session!.userId != owner) {
        throw const ApiException(
          'La sesión cambió. Inicia sesión de nuevo.',
          statusCode: 401,
        );
      }
      // Otra solicitud puede haber renovado ya el token que usamos. No volver
      // a rotarlo: invalidaría la respuesta que esa solicitud está usando.
      if (_session!.accessToken == sentToken) await _refresh();
      if (_session == null) {
        throw const ApiException('Inicia sesión de nuevo.', statusCode: 401);
      }
      if (_session!.userId != owner) {
        throw const ApiException(
          'La cuenta activa cambió. Repite la operación.',
          statusCode: 401,
        );
      }
      final retryToken = _session!.accessToken;
      response = await _send(method, path, data, retryToken);
      if (response.statusCode == 401 && _session?.accessToken == retryToken) {
        await clearSession(expired: true);
      }
    }
    return response;
  }

  Future<dynamic> json(
    String method,
    String path, {
    Map<String, dynamic>? data,
  }) async => decode(await request(method, path, data: data));
}
