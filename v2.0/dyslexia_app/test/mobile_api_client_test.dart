import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:dyslexia_app/data/services/api_exception.dart';
import 'package:dyslexia_app/data/services/auth/mobile_api_client.dart';
import 'package:dyslexia_app/data/services/auth/secure_session_store.dart';

class _Store implements SessionTokenStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String next) async {
    value = next;
  }

  @override
  Future<void> clear() async {
    value = null;
  }
}

Map<String, dynamic> session({
  String access = 'access-one',
  String refresh = 'refresh-one',
  bool expired = false,
}) => {
  'profile': {'id': 'remote-user'},
  'access_token': access,
  'refresh_token': refresh,
  'access_expires_at': DateTime.now()
      .toUtc()
      .add(Duration(minutes: expired ? -1 : 15))
      .toIso8601String(),
  'refresh_expires_at': DateTime.now()
      .toUtc()
      .add(const Duration(days: 30))
      .toIso8601String(),
};
http.Response jsonResponse(dynamic data, {int status = 200, String? code}) =>
    http.Response(
      jsonEncode({
        'success': status < 300,
        'data': data,
        'message': 'Mensaje del servidor',
        'error_code': code,
      }),
      status,
      headers: {'content-type': 'application/json'},
    );

void main() {
  test('un 401 tardío no provoca una segunda renovación ni cierra la sesión nueva', () async {
    var renewals = 0;
    var oldRequests = 0;
    final api = MobileApiClient.forTesting(store: _Store(), client: MockClient((request) async {
      if (request.url.path.endsWith('/auth/refresh')) {
        renewals++;
        return jsonResponse(session(access: 'access-two', refresh: 'refresh-two'));
      }
      if (request.headers['Authorization'] == 'Bearer access-one') {
        oldRequests++;
        await Future<void>.delayed(Duration(milliseconds: oldRequests == 1 ? 1 : 50));
        return jsonResponse(null, status: 401);
      }
      expect(request.headers['Authorization'], 'Bearer access-two');
      return jsonResponse([]);
    }));
    await api.acceptSession(session());
    await Future.wait([api.json('GET', '/mobile/children'), api.json('GET', '/mobile/results')]);
    expect(renewals, 1);
    expect(api.hasSession, isTrue);
  });
  test('una sesión vuelve a cargarse sin guardar la contraseña', () async {
    final store = _Store();
    final httpClient = MockClient((request) async {
      expect(request.headers['Authorization'], 'Bearer access-one');
      return jsonResponse({'id': 'remote-user'});
    });
    final first = MobileApiClient.forTesting(client: httpClient, store: store);
    await first.acceptSession(session());
    expect(store.value, isNot(contains('password')));
    final nextRun = MobileApiClient.forTesting(
      client: httpClient,
      store: store,
    );
    await nextRun.initialize();
    expect(nextRun.hasSession, isTrue);
    expect(nextRun.userId, 'remote-user');
    expect(await nextRun.json('GET', '/auth/me'), {'id': 'remote-user'});
  });

  test('dos solicitudes simultáneas comparten una sola renovación', () async {
    final store = _Store();
    var renewals = 0;
    final api = MobileApiClient.forTesting(
      store: store,
      client: MockClient((request) async {
        if (request.url.path.endsWith('/auth/refresh')) {
          renewals++;
          await Future<void>.delayed(const Duration(milliseconds: 10));
          expect(jsonDecode(request.body)['refresh_token'], 'refresh-one');
          return jsonResponse(
            session(access: 'access-two', refresh: 'refresh-two'),
          );
        }
        expect(request.headers['Authorization'], 'Bearer access-two');
        return jsonResponse([]);
      }),
    );
    await api.acceptSession(session(expired: true));
    await Future.wait([
      api.json('GET', '/mobile/children'),
      api.json('GET', '/mobile/results'),
    ]);
    expect(renewals, 1);
    expect(store.value, contains('refresh-two'));
  });

  test('una sesión revocada se elimina y solicita volver al login', () async {
    final store = _Store();
    final previous = MobileApiClient.sessionExpired.value;
    final api = MobileApiClient.forTesting(
      store: store,
      client: MockClient((_) async => jsonResponse(null, status: 401)),
    );
    await api.acceptSession(session());
    await expectLater(
      api.json('GET', '/auth/me'),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 401)),
    );
    expect(api.hasSession, isFalse);
    expect(store.value, isNull);
    expect(MobileApiClient.sessionExpired.value, previous + 1);
  });

  test('un fallo de red no destruye una sesión validada previamente', () async {
    final store = _Store();
    final api = MobileApiClient.forTesting(
      store: store,
      client: MockClient((_) async => throw http.ClientException('offline')),
    );
    await api.acceptSession(session());
    await expectLater(
      api.json('GET', '/mobile/children'),
      throwsA(isA<ApiException>()),
    );
    expect(api.hasSession, isTrue);
    expect(store.value, isNotNull);
  });

  test(
    'el transporte conserva audio binario y no lo interpreta como JSON',
    () async {
      final api = MobileApiClient.forTesting(
        store: _Store(),
        client: MockClient((request) async {
          expect(request.headers['Authorization'], 'Bearer access-one');
          return http.Response.bytes(
            [82, 73, 70, 70, 0, 1, 2, 255],
            200,
            headers: {'content-type': 'audio/wav'},
          );
        }),
      );
      await api.acceptSession(session());
      final audio = await api.request(
        'POST',
        '/speech/synthesize',
        data: {'text': 'Hola'},
      );
      expect(audio.bodyBytes, [82, 73, 70, 70, 0, 1, 2, 255]);
    },
  );

  test('salir mientras se renueva no resucita la sesión', () async {
    final store = _Store();
    final api = MobileApiClient.forTesting(
      store: store,
      client: MockClient((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 40));
        return jsonResponse(session(access: 'late-access'));
      }),
    );
    await api.acceptSession(session(expired: true));
    final request = api.json('GET', '/auth/me');
    final assertion = expectLater(request, throwsA(isA<ApiException>()));
    await Future<void>.delayed(const Duration(milliseconds: 10));
    await api.clearSession();
    await assertion;
    expect(api.hasSession, isFalse);
    expect(store.value, isNull);
  });
}
