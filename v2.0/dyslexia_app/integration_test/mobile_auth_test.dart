import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';

import 'package:dyslexia_app/data/services/api_exception.dart';
import 'package:dyslexia_app/data/services/auth/mobile_api_client.dart';
import 'package:dyslexia_app/data/services/auth/secure_session_store.dart';

/// Usa cuentas ficticias que elimina al terminar. No toca las sesiones reales.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Android conserva la sesión segura y TiDB aísla a dos tutores', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: Text('Verificando acceso centralizado')),
        ),
      ),
    );
    await tester.runAsync(() async {
      final stamp = DateTime.now().microsecondsSinceEpoch;
      final clients = <http.Client>[];
      final stores = <SecureSessionStore>[];
      final accounts = <String>[];
      final password = 'PruebaNativa${stamp}Aa!';
      MobileApiClient api(String key) {
        final client = http.Client();
        final store = SecureSessionStore(key: key);
        clients.add(client);
        stores.add(store);
        return MobileApiClient.forTesting(client: client, store: store);
      }

      final first = api('test_mobile_first_$stamp');
      final second = api('test_mobile_second_$stamp');
      try {
        final sessions = <Map<String, dynamic>>[];
        for (var i = 0; i < 2; i++) {
          final username = 'native_${stamp}_$i';
          accounts.add(username);
          final client = i == 0 ? first : second;
          final data = Map<String, dynamic>.from(
            await client.publicJson('POST', '/auth/register', {
                  'username': username,
                  'email': '$username@example.test',
                  'name': 'Prueba técnica temporal',
                  'age': 30,
                  'password': password,
                })
                as Map,
          );
          await client.acceptSession(data);
          sessions.add(data);
        }
        final restarted = api('test_mobile_first_$stamp');
        await restarted.initialize();
        expect(restarted.userId, sessions.first['profile']['id']);
        final profile = await restarted.json('GET', '/auth/me') as Map;
        expect(profile['id'], restarted.userId);
        final created =
            await restarted.json(
                  'POST',
                  '/mobile/children',
                  data: {
                    'name': 'Perfil temporal',
                    'age': 8,
                    'gender': 'Female',
                    'consent': true,
                    'native_lang': true,
                    'other_lang': false,
                    'client_id': 'native-child-$stamp',
                  },
                )
                as Map;
        expect(await second.json('GET', '/mobile/children'), isEmpty);
        await expectLater(
          second.json('GET', '/mobile/children/${created['id']}'),
          throwsA(
            isA<ApiException>().having((e) => e.statusCode, 'status', 404),
          ),
        );
        await restarted.json('POST', '/auth/logout');
        await restarted.clearSession();
        expect(restarted.hasSession, isFalse);
        debugPrint(
          'AUTENTICACIÓN: registro, restauración segura, aislamiento y logout correctos.',
        );
      } finally {
        for (final username in accounts) {
          final cleanup = api('test_cleanup_${username}_$stamp');
          try {
            final data = Map<String, dynamic>.from(
              await cleanup.publicJson('POST', '/auth/login', {
                    'username': username,
                    'password': password,
                  })
                  as Map,
            );
            await cleanup.acceptSession(data);
            await cleanup.json('DELETE', '/auth/me');
          } on ApiException {
            /* Puede no haberse creado si falló el registro. */
          }
        }
        for (final store in stores) {
          await store.clear();
        }
        for (final client in clients) {
          client.close();
        }
      }
    });
  });
}
