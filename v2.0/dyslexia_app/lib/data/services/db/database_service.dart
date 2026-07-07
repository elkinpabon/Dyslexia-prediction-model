import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:logger/logger.dart';
import '../../models/user_profile.dart';
import '../../models/activity_result.dart';
import '../../models/child_profile.dart';
import '../../models/pending_screening.dart';
import '../../models/round_data.dart';

/// Servicio de base de datos SQLite para autenticación y gestión de usuarios
class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  factory DatabaseService() => _instance;
  DatabaseService._internal();

  static Database? _database;
  final _logger = Logger();

  static const String _usersTable = 'users';
  static const String _activityResultsTable = 'activity_results';
  static const String _childrenTable = 'children';
  static const String _pendingScreeningsTable = 'pending_screenings';

  /// Inicializar la base de datos
  Future<Database> get database async {
    _database ??= await _initializeDatabase();
    return _database!;
  }

  /// Inicializar y crear tablas
  Future<Database> _initializeDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'dyslexia_app.db');

    _logger.i('Database path: $path');

    try {
      return await openDatabase(
        path,
        version: 6,
        onCreate: _createTables,
        onUpgrade: _onUpgrade,
      );
    } catch (e) {
      _logger.e('Error opening database: $e');
      _logger.i('Attempting to delete and recreate database...');

      try {
        // Borrar la BD corrupta
        await deleteDatabase(path);
        _logger.i('Database deleted, recreating...');

        // Recrear
        return await openDatabase(
          path,
          version: 6,
          onCreate: _createTables,
          onUpgrade: _onUpgrade,
        );
      } catch (e2) {
        _logger.e('Failed to recreate database: $e2');
        rethrow;
      }
    }
  }

  /// Actualizar base de datos
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    _logger.i('Upgrading database from version $oldVersion to $newVersion');

    if (oldVersion < 2) {
      // Crear tabla de niños
      _logger.i('Creating children table...');
      await db.execute('''
        CREATE TABLE IF NOT EXISTS $_childrenTable (
          id TEXT PRIMARY KEY,
          tutorId TEXT NOT NULL,
          name TEXT NOT NULL,
          age INTEGER NOT NULL,
          dateOfBirth TEXT,
          notes TEXT,
          createdAt TEXT NOT NULL,
          updatedAt TEXT,
          FOREIGN KEY (tutorId) REFERENCES $_usersTable (id)
        )
      ''');

      // Agregar columna childId a activity_results
      _logger.i('Adding childId column to activity_results...');
      try {
        await db.execute('''
          ALTER TABLE $_activityResultsTable ADD COLUMN childId TEXT
        ''');
      } catch (e) {
        _logger.w('childId column may already exist: $e');
      }
    }

    if (oldVersion < 3) {
      _logger.i('Verifying all tables exist in version 3...');
      // Asegurar que todas las tablas existen
      try {
        await db.execute('''
          CREATE TABLE IF NOT EXISTS $_childrenTable (
            id TEXT PRIMARY KEY,
            tutorId TEXT NOT NULL,
            name TEXT NOT NULL,
            age INTEGER NOT NULL,
            dateOfBirth TEXT,
            notes TEXT,
            createdAt TEXT NOT NULL,
            updatedAt TEXT,
            FOREIGN KEY (tutorId) REFERENCES $_usersTable (id)
          )
        ''');
        _logger.i('Children table ready');
      } catch (e) {
        _logger.e('Error creating children table: $e');
      }
    }

    if (oldVersion < 4) {
      // Género del niño (feature demográfica del modelo ML).
      _logger.i('Adding gender column to children...');
      try {
        await db.execute('''
          ALTER TABLE $_childrenTable
          ADD COLUMN gender TEXT NOT NULL DEFAULT 'Male'
        ''');
      } catch (e) {
        _logger.w('gender column may already exist: $e');
      }
    }

    if (oldVersion < 5) {
      // Idiomas del niño (features demográficas del modelo ML) y tabla de
      // cribados pendientes de evaluación (soporte offline).
      _logger.i('Adding language columns and pending_screenings table...');
      for (final statement in [
        "ALTER TABLE $_childrenTable ADD COLUMN nativeLang INTEGER NOT NULL DEFAULT 1",
        "ALTER TABLE $_childrenTable ADD COLUMN otherLang INTEGER NOT NULL DEFAULT 0",
      ]) {
        try {
          await db.execute(statement);
        } catch (e) {
          _logger.w('language column may already exist: $e');
        }
      }
      await _createPendingScreeningsTable(db);
    }

    if (oldVersion < 6) {
      // Tipo de resultado: 'screening' (con predicción ML) o 'practice'
      // (juegos, solo métricas locales). Las filas previas eran cribados.
      _logger.i('Adding kind column to activity_results...');
      try {
        await db.execute('''
          ALTER TABLE $_activityResultsTable
          ADD COLUMN kind TEXT NOT NULL DEFAULT 'screening'
        ''');
      } catch (e) {
        _logger.w('kind column may already exist: $e');
      }

      // Consentimiento del tutor para el tratamiento de datos del niño.
      try {
        await db.execute('''
          ALTER TABLE $_childrenTable
          ADD COLUMN consent INTEGER NOT NULL DEFAULT 0
        ''');
      } catch (e) {
        _logger.w('consent column may already exist: $e');
      }
    }
  }

  /// Crear tablas
  Future<void> _createTables(Database db, int version) async {
    _logger.i('Creating database tables...');

    // Tabla de usuarios
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_usersTable (
        id TEXT PRIMARY KEY,
        username TEXT UNIQUE NOT NULL,
        password TEXT NOT NULL,
        email TEXT UNIQUE NOT NULL,
        fullName TEXT NOT NULL,
        age INTEGER NOT NULL,
        createdAt TEXT NOT NULL,
        updatedAt TEXT NOT NULL
      )
    ''');

    // Tabla de perfiles de niños
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_childrenTable (
        id TEXT PRIMARY KEY,
        tutorId TEXT NOT NULL,
        name TEXT NOT NULL,
        age INTEGER NOT NULL,
        gender TEXT NOT NULL DEFAULT 'Male',
        nativeLang INTEGER NOT NULL DEFAULT 1,
        otherLang INTEGER NOT NULL DEFAULT 0,
        consent INTEGER NOT NULL DEFAULT 0,
        dateOfBirth TEXT,
        notes TEXT,
        createdAt TEXT NOT NULL,
        updatedAt TEXT,
        FOREIGN KEY (tutorId) REFERENCES $_usersTable (id)
      )
    ''');

    // Tabla de resultados de actividades
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_activityResultsTable (
        id TEXT PRIMARY KEY,
        userId TEXT NOT NULL,
        childId TEXT,
        activityId TEXT NOT NULL,
        activityName TEXT NOT NULL,
        timestamp TEXT NOT NULL,
        result TEXT NOT NULL,
        probability REAL NOT NULL,
        confidence REAL NOT NULL,
        kind TEXT NOT NULL DEFAULT 'screening',
        details TEXT NOT NULL,
        durationSeconds INTEGER NOT NULL,
        FOREIGN KEY (userId) REFERENCES $_usersTable (id),
        FOREIGN KEY (childId) REFERENCES $_childrenTable (id)
      )
    ''');

    await _createPendingScreeningsTable(db);

    _logger.i('Database tables created successfully');
  }

  /// Tabla de cribados terminados pero aún no evaluados por el modelo
  /// (soporte offline: el payload crudo se guarda como JSON).
  Future<void> _createPendingScreeningsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_pendingScreeningsTable (
        id TEXT PRIMARY KEY,
        userId TEXT NOT NULL,
        childId TEXT NOT NULL,
        payload TEXT NOT NULL,
        createdAt TEXT NOT NULL
      )
    ''');
  }

  // ==================== SEGURIDAD DE CONTRASEÑAS ====================

  /// Iteraciones de PBKDF2 (HMAC-SHA256). Suficiente para un dispositivo
  /// móvil sin penalizar el login.
  static const int _pbkdf2Iterations = 10000;

  /// PBKDF2-HMAC-SHA256 según RFC 2898 (dkLen = 32 bytes = un bloque):
  /// U1 = HMAC(password, salt || INT_BE(1)); Ui = HMAC(password, U(i-1));
  /// resultado = U1 xor U2 xor ... xor Uc.
  @visibleForTesting
  static List<int> pbkdf2Sha256(
    List<int> password,
    List<int> salt,
    int iterations,
  ) {
    final prf = Hmac(sha256, password);
    var block = prf.convert([...salt, 0, 0, 0, 1]).bytes;
    final result = List<int>.from(block);
    for (var i = 1; i < iterations; i++) {
      block = prf.convert(block).bytes;
      for (var j = 0; j < result.length; j++) {
        result[j] ^= block[j];
      }
    }
    return result;
  }

  /// Derivación del esquema ANTERIOR (no era PBKDF2 estándar). Se conserva
  /// solo para verificar hashes ya almacenados; al hacer login con éxito
  /// se re-almacenan con [pbkdf2Sha256].
  static List<int> _legacyDerive(String password, List<int> salt) {
    var block = Hmac(sha256, salt).convert(utf8.encode(password)).bytes;
    final result = List<int>.from(block);
    for (var i = 1; i < _pbkdf2Iterations; i++) {
      block = Hmac(sha256, utf8.encode(password)).convert(block).bytes;
      for (var j = 0; j < result.length; j++) {
        result[j] ^= block[j];
      }
    }
    return result;
  }

  /// Comparación en tiempo constante (no corta en el primer byte distinto).
  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  /// Deriva un hash con formato `pbkdf2:<iteraciones>:<saltB64>:<hashB64>`.
  static String _hashPassword(String password) {
    final salt = List<int>.generate(16, (_) => Random.secure().nextInt(256));
    final derived = pbkdf2Sha256(utf8.encode(password), salt, _pbkdf2Iterations);
    return 'pbkdf2:$_pbkdf2Iterations:${base64Encode(salt)}:'
        '${base64Encode(derived)}';
  }

  /// Verifica una contraseña contra el hash almacenado.
  ///
  /// `needsRehash` indica que el registro usa un formato anterior (texto
  /// plano o el esquema legado) y debe re-almacenarse con PBKDF2 real.
  @visibleForTesting
  static ({bool ok, bool needsRehash}) checkPassword(
    String password,
    String stored,
  ) {
    if (stored.startsWith('pbkdf2:')) {
      final parts = stored.split(':');
      final iterations = parts.length == 4 ? int.tryParse(parts[1]) : null;
      if (iterations == null || iterations <= 0) {
        return (ok: false, needsRehash: false);
      }
      final salt = base64Decode(parts[2]);
      final expected = base64Decode(parts[3]);

      final derived = pbkdf2Sha256(utf8.encode(password), salt, iterations);
      if (_constantTimeEquals(derived, expected)) {
        return (ok: true, needsRehash: false);
      }

      // Hash creado por el esquema anterior (pre-RFC 2898): verificar con
      // esa derivación y migrar en el login.
      final legacy = _legacyDerive(password, salt);
      return (
        ok: _constantTimeEquals(legacy, expected),
        needsRehash: true,
      );
    }

    // Formato más antiguo: texto plano.
    return (ok: stored == password, needsRehash: true);
  }

  // ==================== USUARIOS ====================

  /// Registrar nuevo usuario
  Future<UserProfile?> registerUser({
    required String username,
    required String password,
    required String email,
    required String fullName,
    required int age,
  }) async {
    try {
      final db = await database;

      // Verificar si usuario ya existe
      final existing = await db.query(
        _usersTable,
        where: 'username = ? OR email = ?',
        whereArgs: [username, email],
      );

      if (existing.isNotEmpty) {
        _logger.w('Usuario o email ya existe');
        return null;
      }

      final now = DateTime.now().toIso8601String();
      final id = 'user_${DateTime.now().millisecondsSinceEpoch}';

      await db.insert(_usersTable, {
        'id': id,
        'username': username,
        'password': _hashPassword(password),
        'email': email,
        'fullName': fullName,
        'age': age,
        'createdAt': now,
        'updatedAt': now,
      });

      _logger.i('Usuario registrado: $username');

      return UserProfile(
        id: id,
        name: fullName,
        age: age,
        createdAt: DateTime.parse(now),
      );
    } catch (e) {
      _logger.e('Error registrando usuario: $e');
      return null;
    }
  }

  /// Iniciar sesión
  Future<UserProfile?> loginUser({
    required String username,
    required String password,
  }) async {
    try {
      final db = await database;

      final result = await db.query(
        _usersTable,
        where: 'username = ?',
        whereArgs: [username],
      );

      if (result.isEmpty) {
        _logger.w('Credenciales inválidas');
        return null;
      }

      final user = result.first;
      final stored = user['password'] as String;

      final check = checkPassword(password, stored);
      if (!check.ok) {
        _logger.w('Credenciales inválidas');
        return null;
      }

      // Migración transparente: texto plano o esquema de hash anterior se
      // re-almacenan con PBKDF2 real (RFC 2898).
      if (check.needsRehash) {
        await db.update(
          _usersTable,
          {'password': _hashPassword(password)},
          where: 'id = ?',
          whereArgs: [user['id']],
        );
        _logger.i('Contraseña migrada a PBKDF2');
      }

      return UserProfile(
        id: user['id'] as String,
        name: user['fullName'] as String,
        age: user['age'] as int,
        createdAt: DateTime.parse(user['createdAt'] as String),
      );
    } catch (e) {
      _logger.e('Error en login: $e');
      return null;
    }
  }

  /// Restablece la contraseña verificando el email registrado.
  ///
  /// Las cuentas son 100% locales (no existe servidor de correo), así que
  /// el email registrado en la cuenta actúa como factor de verificación:
  /// solo quien lo conozca puede restablecer. Limitación documentada en
  /// la tesis; suficiente para el contexto de un dispositivo familiar.
  Future<bool> resetPassword({
    required String username,
    required String email,
    required String newPassword,
  }) async {
    try {
      final db = await database;

      final rows = await db.query(
        _usersTable,
        where: 'username = ?',
        whereArgs: [username],
      );
      if (rows.isEmpty) {
        _logger.w('Reset de contraseña: usuario no encontrado');
        return false;
      }

      final user = rows.first;
      final storedEmail =
          (user['email'] as String?)?.trim().toLowerCase() ?? '';
      if (storedEmail.isEmpty ||
          storedEmail != email.trim().toLowerCase()) {
        _logger.w('Reset de contraseña: el email no coincide');
        return false;
      }

      await db.update(
        _usersTable,
        {
          'password': _hashPassword(newPassword),
          'updatedAt': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [user['id']],
      );

      _logger.i('Contraseña restablecida para $username');
      return true;
    } catch (e) {
      _logger.e('Error restableciendo contraseña: $e');
      return false;
    }
  }

  /// Elimina la cuenta del tutor y TODOS sus datos derivados (niños,
  /// resultados y cribados pendientes). Irreversible: derecho al olvido.
  Future<bool> deleteUserAccount(String userId) async {
    try {
      final db = await database;

      await db.transaction((txn) async {
        await txn.delete(
          _activityResultsTable,
          where: 'userId = ?',
          whereArgs: [userId],
        );
        await txn.delete(
          _pendingScreeningsTable,
          where: 'userId = ?',
          whereArgs: [userId],
        );
        await txn.delete(
          _childrenTable,
          where: 'tutorId = ?',
          whereArgs: [userId],
        );
        await txn.delete(
          _usersTable,
          where: 'id = ?',
          whereArgs: [userId],
        );
      });

      _logger.i('Cuenta eliminada con todos sus datos: $userId');
      return true;
    } catch (e) {
      _logger.e('Error eliminando cuenta: $e');
      return false;
    }
  }

  /// Obtener usuario por nombre de usuario
  Future<UserProfile?> getUserByUsername(String username) async {
    try {
      final db = await database;

      final result = await db.query(
        _usersTable,
        where: 'username = ?',
        whereArgs: [username],
      );

      if (result.isEmpty) return null;

      final user = result.first;

      return UserProfile(
        id: user['id'] as String,
        name: user['fullName'] as String,
        age: user['age'] as int,
        createdAt: DateTime.parse(user['createdAt'] as String),
      );
    } catch (e) {
      _logger.e('Error obteniendo usuario por username: $e');
      return null;
    }
  }

  /// Obtener usuario por ID
  Future<UserProfile?> getUserById(String userId) async {
    try {
      final db = await database;

      final result = await db.query(
        _usersTable,
        where: 'id = ?',
        whereArgs: [userId],
      );

      if (result.isEmpty) return null;

      final user = result.first;

      return UserProfile(
        id: user['id'] as String,
        name: user['fullName'] as String,
        age: user['age'] as int,
        createdAt: DateTime.parse(user['createdAt'] as String),
      );
    } catch (e) {
      _logger.e('Error obteniendo usuario: $e');
      return null;
    }
  }

  /// Actualizar perfil de usuario
  Future<bool> updateUserProfile({
    required String userId,
    required String fullName,
    required int age,
  }) async {
    try {
      final db = await database;

      await db.update(
        _usersTable,
        {
          'fullName': fullName,
          'age': age,
          'updatedAt': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [userId],
      );

      _logger.i('Perfil actualizado: $userId');
      return true;
    } catch (e) {
      _logger.e('Error actualizando perfil: $e');
      return false;
    }
  }

  // ==================== PERFILES DE NIÑOS ====================

  /// Crear perfil de niño
  Future<ChildProfile?> createChild({
    required String tutorId,
    required String name,
    required int age,
    String gender = 'Male',
    bool nativeLang = true,
    bool otherLang = false,
    bool consent = false,
    DateTime? dateOfBirth,
    String? notes,
  }) async {
    try {
      _logger.i('Creando niño: name="$name", age=$age, tutorId=$tutorId');

      final db = await database;
      final now = DateTime.now().toIso8601String();
      final id = 'child_${DateTime.now().millisecondsSinceEpoch}';

      final childData = {
        'id': id,
        'tutorId': tutorId,
        'name': name,
        'age': age,
        'gender': gender,
        'nativeLang': nativeLang ? 1 : 0,
        'otherLang': otherLang ? 1 : 0,
        'consent': consent ? 1 : 0,
        'dateOfBirth': dateOfBirth?.toIso8601String(),
        'notes': notes,
        'createdAt': now,
        'updatedAt': now,
      };

      _logger.i('Datos a guardar: $childData');

      await db.insert(_childrenTable, childData);

      _logger.i('Perfil de niño creado exitosamente: $name (ID: $id)');

      return ChildProfile(
        id: id,
        tutorId: tutorId,
        name: name,
        age: age,
        gender: gender,
        nativeLang: nativeLang,
        otherLang: otherLang,
        consent: consent,
        dateOfBirth: dateOfBirth,
        notes: notes,
        createdAt: DateTime.parse(now),
        updatedAt: DateTime.parse(now),
      );
    } catch (e) {
      _logger.e('Error creando perfil de niño: $e');
      return null;
    }
  }

  /// Obtener todos los niños de un tutor
  Future<List<ChildProfile>> getChildrenByTutor(String tutorId) async {
    try {
      final db = await database;

      final results = await db.query(
        _childrenTable,
        where: 'tutorId = ?',
        whereArgs: [tutorId],
        orderBy: 'createdAt DESC',
      );

      return results.map(_mapToChildProfile).toList();
    } catch (e) {
      _logger.e('Error obteniendo niños: $e');
      return [];
    }
  }

  /// Obtener niño por ID
  Future<ChildProfile?> getChildById(String childId) async {
    try {
      final db = await database;

      final results = await db.query(
        _childrenTable,
        where: 'id = ?',
        whereArgs: [childId],
      );

      if (results.isEmpty) return null;

      return _mapToChildProfile(results.first);
    } catch (e) {
      _logger.e('Error obteniendo niño: $e');
      return null;
    }
  }

  /// Actualizar perfil de niño
  Future<bool> updateChild({
    required String childId,
    required String name,
    required int age,
    String gender = 'Male',
    bool nativeLang = true,
    bool otherLang = false,
    bool consent = false,
    DateTime? dateOfBirth,
    String? notes,
  }) async {
    try {
      final db = await database;

      await db.update(
        _childrenTable,
        {
          'name': name,
          'age': age,
          'gender': gender,
          'nativeLang': nativeLang ? 1 : 0,
          'otherLang': otherLang ? 1 : 0,
          'consent': consent ? 1 : 0,
          'dateOfBirth': dateOfBirth?.toIso8601String(),
          'notes': notes,
          'updatedAt': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [childId],
      );

      _logger.i('Perfil de niño actualizado: $childId');
      return true;
    } catch (e) {
      _logger.e('Error actualizando perfil de niño: $e');
      return false;
    }
  }

  /// Eliminar perfil de niño y TODOS sus datos derivados.
  ///
  /// Derecho al olvido: si el tutor retira al niño, sus resultados de
  /// cribado y cribados pendientes se eliminan también — nunca quedan
  /// filas huérfanas con predicciones del menor.
  Future<bool> deleteChild(String childId) async {
    try {
      final db = await database;

      await db.transaction((txn) async {
        await txn.delete(
          _activityResultsTable,
          where: 'childId = ?',
          whereArgs: [childId],
        );
        await txn.delete(
          _pendingScreeningsTable,
          where: 'childId = ?',
          whereArgs: [childId],
        );
        await txn.delete(
          _childrenTable,
          where: 'id = ?',
          whereArgs: [childId],
        );
      });

      _logger.i('Perfil de niño y sus datos eliminados: $childId');
      return true;
    } catch (e) {
      _logger.e('Error eliminando perfil de niño: $e');
      return false;
    }
  }

  /// Mapear resultado de BD a ChildProfile.
  ///
  /// Delegado al modelo: así los campos demográficos del modelo ML
  /// (gender, nativeLang, otherLang) no pueden quedarse fuera del mapeo.
  ChildProfile _mapToChildProfile(Map<String, dynamic> map) =>
      ChildProfile.fromMap(map);

  // ==================== RESULTADOS DE ACTIVIDADES ====================

  /// Guardar resultado de actividad
  Future<bool> saveActivityResult({
    required String userId,
    String? childId,
    required ActivityResult result,
  }) async {
    try {
      _logger.i('Intentando guardar resultado...');
      _logger.i('   userId: $userId');
      _logger.i('   childId: $childId');
      _logger.i('   activityName: ${result.activityName}');

      final db = await database;

      final id = 'result_${DateTime.now().millisecondsSinceEpoch}';

      final dataToInsert = {
        'id': id,
        'userId': userId,
        'childId': childId,
        'activityId': result.activityId,
        'activityName': result.activityName,
        'timestamp': result.timestamp.toIso8601String(),
        'result': result.result,
        'probability': result.probability,
        'confidence': result.confidence,
        'kind': result.kind,
        'details': _encodeJson(result.details),
        'durationSeconds': result.duration.inSeconds,
      };

      _logger.i('   Datos a insertar: ${dataToInsert.keys.join(", ")}');

      final insertedId = await db.insert(_activityResultsTable, dataToInsert);

      _logger.i('Resultado guardado exitosamente!');
      _logger.i('   ID insertado: $insertedId');
      _logger.i('   Actividad: ${result.activityName}');

      // Verificar que se guardó
      final verificacion = await db.query(
        _activityResultsTable,
        where: 'childId = ?',
        whereArgs: [childId],
      );
      _logger.i(
        '   Total de resultados para este niño: ${verificacion.length}',
      );

      return true;
    } catch (e, stackTrace) {
      _logger.e('Error guardando resultado: $e');
      _logger.e('   Stack trace: $stackTrace');
      return false;
    }
  }

  /// Obtener resultados de actividad de un usuario
  Future<List<ActivityResult>> getUserActivityResults(String userId) async {
    try {
      final db = await database;

      final results = await db.query(
        _activityResultsTable,
        where: 'userId = ?',
        whereArgs: [userId],
        orderBy: 'timestamp DESC',
      );

      return results.map(_mapToActivityResult).toList();
    } catch (e) {
      _logger.e('Error obteniendo resultados: $e');
      return [];
    }
  }

  /// Obtener resultados de actividad de un niño específico
  Future<List<ActivityResult>> getChildActivityResults(String childId) async {
    try {
      _logger.i('Buscando resultados para childId: $childId');

      final db = await database;

      final results = await db.query(
        _activityResultsTable,
        where: 'childId = ?',
        whereArgs: [childId],
        orderBy: 'timestamp DESC',
      );

      _logger.i('   Resultados encontrados: ${results.length}');
      if (results.isNotEmpty) {
        for (var i = 0; i < results.length; i++) {
          _logger.i(
            '   [$i] ${results[i]['activityName']} - ${results[i]['timestamp']}',
          );
        }
      }

      return results.map(_mapToActivityResult).toList();
    } catch (e, stackTrace) {
      _logger.e('Error obteniendo resultados del niño: $e');
      _logger.e('   Stack trace: $stackTrace');
      return [];
    }
  }

  /// Obtener resultados recientes de un usuario
  Future<List<ActivityResult>> getRecentActivityResults(
    String userId, {
    int limit = 10,
  }) async {
    try {
      final db = await database;

      final results = await db.query(
        _activityResultsTable,
        where: 'userId = ?',
        whereArgs: [userId],
        orderBy: 'timestamp DESC',
        limit: limit,
      );

      return results.map(_mapToActivityResult).toList();
    } catch (e) {
      _logger.e('Error obteniendo resultados recientes: $e');
      return [];
    }
  }

  /// Obtener resultados filtrados por actividad
  Future<List<ActivityResult>> getActivityResultsByType(
    String userId,
    String activityId,
  ) async {
    try {
      final db = await database;

      final results = await db.query(
        _activityResultsTable,
        where: 'userId = ? AND activityId = ?',
        whereArgs: [userId, activityId],
        orderBy: 'timestamp DESC',
      );

      return results.map(_mapToActivityResult).toList();
    } catch (e) {
      _logger.e('Error obteniendo resultados por tipo: $e');
      return [];
    }
  }

  // ==================== CRIBADOS PENDIENTES (OFFLINE) ====================

  /// Guarda las rondas crudas de un cribado ANTES de evaluarlo con el
  /// modelo. Devuelve el id del registro, o null si falla.
  Future<String?> savePendingScreening({
    required String userId,
    required String childId,
    required ActivityRoundResult result,
  }) async {
    try {
      final db = await database;
      final id = 'pending_${DateTime.now().millisecondsSinceEpoch}';

      await db.insert(_pendingScreeningsTable, {
        'id': id,
        'userId': userId,
        'childId': childId,
        'payload': jsonEncode(result.toJson()),
        'createdAt': DateTime.now().toIso8601String(),
      });

      _logger.i('Cribado pendiente guardado: $id');
      return id;
    } catch (e) {
      _logger.e('Error guardando cribado pendiente: $e');
      return null;
    }
  }

  /// Cribados aún sin evaluar, del más antiguo al más reciente
  /// (opcionalmente filtrados por tutor).
  Future<List<PendingScreening>> getPendingScreenings({String? userId}) async {
    try {
      final db = await database;

      final rows = await db.query(
        _pendingScreeningsTable,
        where: userId != null ? 'userId = ?' : null,
        whereArgs: userId != null ? [userId] : null,
        orderBy: 'createdAt ASC',
      );

      return rows
          .map(
            (row) => PendingScreening(
              id: row['id'] as String,
              userId: row['userId'] as String,
              childId: row['childId'] as String,
              result: ActivityRoundResult.fromJson(
                jsonDecode(row['payload'] as String) as Map<String, dynamic>,
              ),
              createdAt: DateTime.parse(row['createdAt'] as String),
            ),
          )
          .toList();
    } catch (e) {
      _logger.e('Error obteniendo cribados pendientes: $e');
      return [];
    }
  }

  /// Elimina un cribado pendiente (tras evaluarlo y guardarlo con éxito).
  Future<bool> deletePendingScreening(String id) async {
    try {
      final db = await database;
      await db.delete(
        _pendingScreeningsTable,
        where: 'id = ?',
        whereArgs: [id],
      );
      _logger.i('Cribado pendiente eliminado: $id');
      return true;
    } catch (e) {
      _logger.e('Error eliminando cribado pendiente: $e');
      return false;
    }
  }

  // ==================== MÉTODOS AUXILIARES ====================

  /// Mapear resultado de BD a ActivityResult
  ActivityResult _mapToActivityResult(Map<String, dynamic> map) {
    return ActivityResult(
      activityId: map['activityId'] as String,
      activityName: map['activityName'] as String,
      timestamp: DateTime.parse(map['timestamp'] as String),
      result: map['result'] as String,
      probability: (map['probability'] as num).toDouble(),
      confidence: (map['confidence'] as num).toDouble(),
      kind: (map['kind'] as String?) ?? ActivityResultKind.screening,
      details: _decodeJson(map['details'] as String),
      duration: Duration(seconds: map['durationSeconds'] as int),
    );
  }

  /// Codificar JSON como string
  String _encodeJson(Map<String, dynamic> data) {
    return jsonEncode(data);
  }

  /// Decodificar JSON desde string.
  ///
  /// Las filas guardadas por versiones anteriores usaban `toString()` en
  /// lugar de JSON: para esas se conserva el texto crudo bajo 'raw'.
  Map<String, dynamic> _decodeJson(String data) {
    try {
      return jsonDecode(data) as Map<String, dynamic>;
    } catch (e) {
      return {'raw': data};
    }
  }

  /// Limpiar todos los datos
  Future<bool> clearAllData() async {
    try {
      final db = await database;
      await db.delete(_activityResultsTable);
      await db.delete(_usersTable);
      _logger.i('Todos los datos eliminados');
      return true;
    } catch (e) {
      _logger.e('Error limpiando datos: $e');
      return false;
    }
  }

  /// Cerrar base de datos
  Future<void> close() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }
}
