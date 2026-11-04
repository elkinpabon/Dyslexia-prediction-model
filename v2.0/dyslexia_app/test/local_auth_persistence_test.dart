import 'dart:ffi';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:logger/logger.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqlite3/open.dart' as sqlite_loader;

import 'package:dyslexia_app/data/services/db/database_service.dart';
import 'package:dyslexia_app/data/services/db/local_auth_exception.dart';
import 'package:dyslexia_app/data/models/user_profile.dart';
import 'package:dyslexia_app/data/models/activity_result.dart';
import 'dart:convert';

const password = 'ClaveDePrueba123!';
const oldHash =
    'pbkdf2:10000:c2FsdC10ZXN0LWN1ZW50YQ==:6fw7qqqQsDiksgW2C7LDhG9HjXoPFZWVF2wtg+eAPh8=';

void main() {
  Logger.level = Level.off;
  sqfliteFfiInit();
  if (Platform.isWindows) {
    sqlite_loader.open.overrideFor(
      sqlite_loader.OperatingSystem.windows,
      () => DynamicLibrary.open('winsqlite3.dll'),
    );
  }
  late Directory folder;
  late String path;
  final services = <DatabaseService>[];

  DatabaseService service() {
    final result = DatabaseService.forTesting(
      path: path,
      factory: databaseFactoryFfiNoIsolate,
    );
    services.add(result);
    return result;
  }

  Future<void> seed(
    Database db,
    String stored, {
    String username = 'TutorAntiguo',
    String id = 'legacy-user',
  }) async {
    await db.insert('users', {
      'id': id,
      'username': username,
      'password': stored,
      'email': '$id@example.test',
      'fullName': 'Tutor de prueba',
      'age': 30,
      'createdAt': '2026-01-01T00:00:00.000',
      'updatedAt': '2026-01-01T00:00:00.000',
    });
  }

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('dyslexia-auth-test-');
    path = '${folder.path}${Platform.pathSeparator}accounts.db';
  });
  tearDown(() async {
    for (final instance in services) {
      await instance.close();
    }
    services.clear();
    await folder.delete(recursive: true);
  });

  test(
    'registro y contraseña sobreviven al cierre y a una nueva instancia',
    () async {
      final first = service();
      final registered = await first.registerUser(
        username: '  MiTutor  ',
        password: password,
        email: ' TUTOR@example.test ',
        fullName: 'Tutor de prueba',
        age: 30,
      );
      expect(registered, isNotNull);
      await first.close();
      final reopened = service();
      final logged = await reopened.loginUser(
        username: '  mitutor  ',
        password: password,
      );
      expect(logged?.id, registered!.id);
      await reopened.close();
      expect(
        (await service().loginUser(
          username: 'MITUTOR',
          password: password,
        ))?.id,
        registered.id,
      );
    },
  );

  for (final stored in [password, oldHash]) {
    test(
      'cuenta antigua migra sin perder perfiles y vuelve a entrar tras reabrir (${stored == password ? 'texto plano' : 'hash legado'})',
      () async {
        final first = service();
        final db = await first.database;
        await seed(db, stored, username: ' TutorAntiguo ');
        await db.insert('children', {
          'id': 'child-test',
          'tutorId': 'legacy-user',
          'name': 'Perfil de prueba',
          'age': 8,
          'createdAt': '2026-01-01T00:00:00.000',
        });
        expect(
          (await first.loginUser(
            username: 'tutorantiguo',
            password: password,
          ))?.id,
          'legacy-user',
        );
        final saved = (await db.query('users')).single['password'] as String;
        expect(saved, startsWith('pbkdf2:'));
        expect(DatabaseService.checkPassword(password, saved).ok, isTrue);
        expect(
          DatabaseService.checkPassword(password, saved).needsRehash,
          isFalse,
        );
        await first.close();
        final reopened = service();
        expect(
          (await reopened.loginUser(
            username: 'TUTORANTIGUO',
            password: password,
          ))?.id,
          'legacy-user',
        );
        expect(await (await reopened.database).query('children'), hasLength(1));
      },
    );
  }

  test('una contraseña incorrecta no cambia la credencial guardada', () async {
    final instance = service();
    final db = await instance.database;
    await seed(db, oldHash);
    expect(
      await instance.loginUser(
        username: 'TutorAntiguo',
        password: 'incorrecta',
      ),
      isNull,
    );
    expect((await db.query('users')).single['password'], oldHash);
  });

  test('recuperar contraseña conserva la cuenta tras otro reinicio', () async {
    final first = service();
    await seed(await first.database, oldHash);
    expect(
      await first.resetPassword(
        username: 'tutorantiguo',
        email: ' LEGACY-USER@EXAMPLE.TEST ',
        newPassword: 'NuevaClave123!',
      ),
      isTrue,
    );
    await first.close();
    final reopened = service();
    expect(
      await reopened.loginUser(username: 'TutorAntiguo', password: password),
      isNull,
    );
    expect(
      (await reopened.loginUser(
        username: 'TutorAntiguo',
        password: 'NuevaClave123!',
      ))?.id,
      'legacy-user',
    );
  });

  test(
    'no atribuye a la contraseña una cuenta ausente ni un hash ilegible',
    () async {
      final instance = service();
      await expectLater(
        instance.loginUser(username: 'ausente', password: password),
        throwsA(
          isA<LocalAuthException>().having(
            (e) => e.reason,
            'motivo',
            LocalAuthFailure.accountNotFound,
          ),
        ),
      );
      await seed(
        await instance.database,
        'pbkdf2:10000:sal-invalida:hash-invalido',
      );
      await expectLater(
        instance.loginUser(username: 'TutorAntiguo', password: password),
        throwsA(
          isA<LocalAuthException>().having(
            (e) => e.reason,
            'motivo',
            LocalAuthFailure.invalidStoredCredentials,
          ),
        ),
      );
    },
  );

  test('no borra ni recrea una base existente que no puede abrirse', () async {
    final original = List<int>.filled(1024, 88);
    final file = File(path);
    await file.writeAsBytes(original);
    final instance = service();
    await expectLater(
      instance.loginUser(username: 'tutor', password: password),
      throwsA(
        isA<LocalAuthException>().having(
          (e) => e.reason,
          'motivo',
          LocalAuthFailure.storageUnavailable,
        ),
      ),
    );
    expect(await file.readAsBytes(), original);
  });

  test('no fusiona cuentas antiguas que solo difieren en mayúsculas', () async {
    final instance = service();
    final db = await instance.database;
    await seed(db, password, username: 'Ana', id: 'ana1');
    await seed(db, 'OtraClave123!', username: 'ANA', id: 'ana2');
    expect(
      (await instance.loginUser(username: 'Ana', password: password))?.id,
      'ana1',
    );
    await expectLater(
      instance.loginUser(username: 'ana', password: password),
      throwsA(
        isA<LocalAuthException>().having(
          (e) => e.reason,
          'motivo',
          LocalAuthFailure.ambiguousUsername,
        ),
      ),
    );
  });

  test('no cambia los espacios ni las mayúsculas de la contraseña', () async {
    final instance = service();
    await instance.registerUser(
      username: 'tutor',
      password: ' Clave123! ',
      email: 'tutor@example.test',
      fullName: 'Tutor',
      age: 30,
    );
    expect(
      await instance.loginUser(username: 'tutor', password: 'Clave123!'),
      isNull,
    );
    expect(
      await instance.loginUser(username: 'tutor', password: ' Clave123! '),
      isNotNull,
    );
  });

  test('actualiza una base v1 a v7 sin perder la cuenta registrada', () async {
    final old = await databaseFactoryFfiNoIsolate.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE users (id TEXT PRIMARY KEY, username TEXT UNIQUE NOT NULL, password TEXT NOT NULL, email TEXT UNIQUE NOT NULL, fullName TEXT NOT NULL, age INTEGER NOT NULL, createdAt TEXT NOT NULL, updatedAt TEXT NOT NULL)',
          );
          await db.execute(
            'CREATE TABLE activity_results (id TEXT PRIMARY KEY, userId TEXT NOT NULL, activityId TEXT NOT NULL, activityName TEXT NOT NULL, timestamp TEXT NOT NULL, result TEXT NOT NULL, probability REAL NOT NULL, confidence REAL NOT NULL, details TEXT NOT NULL, durationSeconds INTEGER NOT NULL)',
          );
        },
      ),
    );
    await seed(old, password);
    await old.close();
    final current = service();
    expect(
      (await current.loginUser(
        username: 'tutorantiguo',
        password: password,
      ))?.id,
      'legacy-user',
    );
    expect(await (await current.database).getVersion(), 7);
    await current.close();
    expect(
      (await service().loginUser(
        username: 'TutorAntiguo',
        password: password,
      ))?.id,
      'legacy-user',
    );
  });

  test(
    'migrar la cuenta conserva niños, resultados y pendientes con el nuevo tutor',
    () async {
      final instance = service();
      final database = await instance.database;
      await seed(database, password);
      await database.insert('children', {
        'id': 'local-child',
        'tutorId': 'legacy-user',
        'name': 'Perfil',
        'age': 8,
        'createdAt': '2026-01-01T00:00:00.000',
      });
      await database.insert('pending_screenings', {
        'id': 'pending-one',
        'userId': 'legacy-user',
        'childId': 'local-child',
        'payload': '{}',
        'createdAt': '2026-01-01T00:00:00.000',
      });
      final candidate = await instance.legacyAccount('tutorantiguo', password);
      expect(candidate?['id'], 'legacy-user');
      expect(candidate!.containsKey('password'), isFalse);
      await instance.cacheServerAccount(
        UserProfile(
          id: 'remote-user',
          name: 'Tutor',
          age: 30,
          createdAt: DateTime(2026),
        ),
        legacyId: 'legacy-user',
      );
      expect(
        (await instance.getChildById('local-child'))!.tutorId,
        'remote-user',
      );
      expect(
        (await database.query('pending_screenings')).single['userId'],
        'remote-user',
      );
      expect(
        await database.query(
          'users',
          where: 'id = ?',
          whereArgs: ['legacy-user'],
        ),
        isEmpty,
      );
      expect(
        await instance.legacyAccount('@remote:remote-user', '!remote-account!'),
        isNull,
      );
    },
  );

  test(
    'la sincronización no cambia el id local ni duplica o empobrece el historial',
    () async {
      final instance = service();
      final database = await instance.database;
      await seed(database, password);
      await database.insert('children', {
        'id': 'local-child',
        'tutorId': 'legacy-user',
        'name': 'Perfil',
        'age': 8,
        'createdAt': '2026-01-01T00:00:00.000',
      });
      await instance.cacheServerAccount(
        UserProfile(
          id: 'remote-user',
          name: 'Tutor',
          age: 30,
          createdAt: DateTime(2026),
        ),
        legacyId: 'legacy-user',
      );
      await instance.cacheRemoteChild('remote-user', {
        'id': 'server-child',
        'user_id': 'remote-user',
        'client_id': 'local-child',
        'name': 'Perfil sincronizado',
        'age': 8,
        'gender': 'Female',
        'native_lang': false,
        'other_lang': true,
        'consent': true,
        'created_at': '2026-01-01T00:00:00.000',
        'updated_at': null,
        'birth_date': null,
        'notes': null,
      });
      expect(await instance.getRemoteChildId('local-child'), 'server-child');
      expect(
        (await instance.getChildrenByTutor('remote-user')).single.id,
        'local-child',
      );
      await instance.saveActivityResult(
        userId: 'remote-user',
        childId: 'local-child',
        result: ActivityResult(
          activityId: 'screening_test',
          activityName: 'Cribado',
          timestamp: DateTime(2026),
          result: 'NO',
          probability: 12,
          confidence: 80,
          duration: const Duration(seconds: 40),
          details: {
            'server_result_id': 42,
            'rounds': [1, 2, 3],
          },
        ),
      );
      final remote = {
        'id': 42,
        'child_id': 'server-child',
        'activity_id': 'screening_test',
        'activity_name': 'Cribado',
        'timestamp': '2026-01-01T00:00:00.000',
        'result': 'NO',
        'probability': 12,
        'confidence': 80,
        'duration_seconds': 40,
        'details': <String, dynamic>{},
      };
      await instance.cacheRemoteResults('remote-user', [remote]);
      await instance.cacheRemoteResults('remote-user', [remote]);
      final saved = (await database.query('activity_results')).single;
      expect(saved['id'], 'remote_42');
      expect(jsonDecode(saved['details'] as String)['rounds'], [1, 2, 3]);
    },
  );
}
