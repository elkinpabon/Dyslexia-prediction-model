import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:logger/logger.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqlite3/open.dart' as sqlite_loader;

import 'package:dyslexia_app/data/services/api_exception.dart';
import 'package:dyslexia_app/data/services/auth/account_repository.dart';
import 'package:dyslexia_app/data/services/auth/mobile_api_client.dart';
import 'package:dyslexia_app/data/services/auth/mobile_auth_service.dart';
import 'package:dyslexia_app/data/services/auth/secure_session_store.dart';
import 'package:dyslexia_app/data/services/db/database_service.dart';
import 'package:dyslexia_app/data/services/db/storage_service.dart';

class _Tokens implements SessionTokenStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String text) async {
    value = text;
  }

  @override
  Future<void> clear() async {
    value = null;
  }
}

http.Response response(dynamic data, [int status = 200]) => http.Response(
  jsonEncode({
    'success': status < 300,
    'data': data,
    'message': 'Error de prueba',
  }),
  status,
);

Map<String, dynamic> authenticated() => {
  'access_token': 'test-access',
  'refresh_token': 'test-refresh',
  'access_expires_at': DateTime.now()
      .toUtc()
      .add(const Duration(minutes: 15))
      .toIso8601String(),
  'refresh_expires_at': DateTime.now()
      .toUtc()
      .add(const Duration(days: 30))
      .toIso8601String(),
  'profile': {
    'id': 'cloud-user',
    'name': 'Tutor',
    'age': 30,
    'username': 'tutor',
    'email': 'tutor@example.test',
    'created_at': '2026-01-01T00:00:00',
  },
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Logger.level = Level.off;
  sqfliteFfiInit();
  if (Platform.isWindows) {
    sqlite_loader.open.overrideFor(
      sqlite_loader.OperatingSystem.windows,
      () => DynamicLibrary.open('winsqlite3.dll'),
    );
  }
  late Directory folder;
  late DatabaseService database;
  final storage = StorageService();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await storage.initialize();
  });
  setUp(() async {
    await storage.prefs.clear();
    folder = await Directory.systemTemp.createTemp('central-account-test-');
    database = DatabaseService.forTesting(
      path: '${folder.path}/accounts.db',
      factory: databaseFactoryFfiNoIsolate,
    );
    final db = await database.database;
    await db.insert('users', {
      'id': 'local-user',
      'username': 'tutor',
      'email': 'tutor@example.test',
      'password': 'LegacyPass123!',
      'fullName': 'Tutor',
      'age': 30,
      'createdAt': '2026-01-01T00:00:00',
      'updatedAt': '2026-01-01T00:00:00',
    });
    await db.insert('children', {
      'id': 'local-child',
      'tutorId': 'local-user',
      'name': 'Perfil',
      'age': 8,
      'gender': 'Female',
      'consent': 1,
      'createdAt': '2026-01-01T00:00:00',
    });
  });
  tearDown(() async {
    await database.close();
    await folder.delete(recursive: true);
  });

  MobileAuthService service(MobileApiClient api) =>
      MobileAuthService.forTesting(
        api: api,
        database: database,
        storage: storage,
        repository: AccountRepository.forTesting(api: api, database: database),
      );

  test(
    'verifica la contraseña local antes de crear la cuenta central y conserva el perfil',
    () async {
      final children = <Map<String, dynamic>>[];
      var registrations = 0;
      final api = MobileApiClient.forTesting(
        store: _Tokens(),
        client: MockClient((request) async {
          if (request.url.path.endsWith('/auth/login')) {
            return response(null, 401);
          }
          if (request.url.path.endsWith('/auth/register')) {
            registrations++;
            final data = jsonDecode(request.body);
            expect(data['password'], 'LegacyPass123!');
            expect(data['email'], 'tutor@example.test');
            expect(data.containsKey('id'), isFalse);
            return response(authenticated(), 201);
          }
          if (request.url.path.endsWith('/mobile/children') &&
              request.method == 'POST') {
            final data = jsonDecode(request.body) as Map<String, dynamic>;
            final child = {
              ...data,
              'id': 'cloud-child',
              'user_id': 'cloud-user',
              'created_at': '2026-01-01T00:00:00',
              'updated_at': null,
            };
            children.add(child);
            return response(child, 201);
          }
          if (request.url.path.endsWith('/mobile/children')) {
            return response(children);
          }
          return response([]);
        }),
      );
      final profile = await service(api).login('tutor', 'LegacyPass123!');
      expect(profile.id, 'cloud-user');
      expect(registrations, 1);
      expect(storage.getUserProfile()?.id, 'cloud-user');
      expect(
        (await database.getChildById('local-child'))!.tutorId,
        'cloud-user',
      );
      expect(await database.getRemoteChildId('local-child'), 'cloud-child');
    },
  );

  test(
    'una contraseña local incorrecta no autoriza registro ni traslado de datos',
    () async {
      var registrations = 0;
      final api = MobileApiClient.forTesting(
        store: _Tokens(),
        client: MockClient((request) async {
          if (request.url.path.endsWith('/auth/register')) registrations++;
          return response(null, 401);
        }),
      );
      await expectLater(
        service(api).login('tutor', 'incorrecta'),
        throwsA(isA<ApiException>()),
      );
      expect(registrations, 0);
      expect(
        (await database.getChildById('local-child'))!.tutorId,
        'local-user',
      );
    },
  );

  test('un fallo de red no convierte el login en validación local', () async {
    final api = MobileApiClient.forTesting(
      store: _Tokens(),
      client: MockClient((_) async => throw http.ClientException('offline')),
    );
    await expectLater(
      service(api).login('tutor', 'LegacyPass123!'),
      throwsA(isA<ApiException>()),
    );
    expect(api.hasSession, isFalse);
    expect(storage.getUserProfile(), isNull);
    expect((await database.getChildById('local-child'))!.tutorId, 'local-user');
  });

  test(
    'una cuenta central válida no absorbe una cuenta local con contraseña distinta',
    () async {
      final api = MobileApiClient.forTesting(
        store: _Tokens(),
        client: MockClient((request) async {
          return request.url.path.endsWith('/auth/login')
              ? response(authenticated())
              : response([]);
        }),
      );
      expect(
        (await service(api).login('tutor', 'CloudPass123!')).id,
        'cloud-user',
      );
      expect(
        (await database.getChildById('local-child'))!.tutorId,
        'local-user',
      );
      expect(await database.getChildrenByTutor('cloud-user'), isEmpty);
    },
  );
}
