import 'dart:convert';

import '../../models/user_profile.dart';
import '../api_exception.dart';
import '../db/database_service.dart';
import '../db/storage_service.dart';
import '../db/local_auth_exception.dart';
import '../db/practice_progress_service.dart';
import '../db/screening_progress_service.dart';
import 'account_repository.dart';
import 'mobile_api_client.dart';

class MobileAuthService {
  static final MobileAuthService _instance = MobileAuthService._();
  factory MobileAuthService() => _instance;
  MobileAuthService._()
    : _api = MobileApiClient(),
      _db = DatabaseService(),
      _storage = StorageService(),
      _repository = AccountRepository();
  MobileAuthService.forTesting({
    required MobileApiClient api,
    required DatabaseService database,
    required StorageService storage,
    required AccountRepository repository,
  }) : _api = api,
       _db = database,
       _storage = storage,
       _repository = repository;

  final MobileApiClient _api;
  final DatabaseService _db;
  final StorageService _storage;
  final AccountRepository _repository;
  bool get hasSession => _api.hasSession;

  Future<UserProfile> _cache(
    Map<String, dynamic> data, {
    String? legacyId,
  }) async {
    final profile = UserProfile.fromServer(
      Map<String, dynamic>.from(data['profile'] as Map),
    );
    if (_api.userId != profile.id) {
      throw const ApiException(
        'La sesión cambió. Repite la operación.',
        statusCode: 401,
      );
    }
    await _db.cacheServerAccount(profile, legacyId: legacyId);
    await _storage.initialize();
    final previous = _storage.getUserProfile();
    if (_api.userId != profile.id) {
      throw const ApiException(
        'La sesión cambió. Repite la operación.',
        statusCode: 401,
      );
    }
    if (previous?.id != profile.id && previous?.id != legacyId) {
      await _storage.clearSelectedChild();
    }
    if (!await _storage.saveUserProfile(profile)) {
      throw const ApiException(
        'No se pudo guardar la sesión en el dispositivo.',
      );
    }
    if (legacyId != null) {
      final raw = _storage.prefs.getString('screening_progress');
      if (raw != null) {
        final progress = jsonDecode(raw) as Map<String, dynamic>;
        if (progress['userId'] == legacyId) {
          progress['userId'] = profile.id;
          await _storage.prefs.setString(
            'screening_progress',
            jsonEncode(progress),
          );
        }
      }
    }
    return profile;
  }

  Future<void> restoreSession() async {
    await _api.initialize();
    if (!_api.hasSession) return;
    final owner = _api.userId;
    try {
      final profile = await _api.json('GET', '/auth/me');
      await _cache({'profile': profile});
    } on ApiException catch (error) {
      if (error.statusCode == 401 && _api.userId == owner) {
        await _api.clearSession();
        await _storage.clearSession();
      }
      // Sin red se permite la caché de una sesión previamente validada;
      // no se vuelve a comprobar la contraseña en SQLite.
    }
  }

  Future<UserProfile> login(String username, String password) async {
    await _api.initialize();
    Map<String, dynamic>? legacy;
    Map<String, dynamic> response;
    try {
      response = Map<String, dynamic>.from(
        await _api.publicJson('POST', '/auth/login', {
              'username': username.trim(),
              'password': password,
            })
            as Map,
      );
    } on ApiException catch (error) {
      if (error.statusCode != 401) rethrow;
      legacy = await _db.legacyAccount(username, password);
      if (legacy == null) rethrow;
      response = Map<String, dynamic>.from(
        await _api.publicJson('POST', '/auth/register', {
              'username': legacy['username'],
              'email': legacy['email'],
              'name': legacy['name'],
              'age': legacy['age'],
              'password': password,
            })
            as Map,
      );
    }
    if (legacy == null) {
      try {
        legacy = await _db.legacyAccount(username, password);
      } on LocalAuthException {
        /* Una cuenta central válida no depende del hash local. */
      }
    }
    await _api.acceptSession(response);
    final profile = await _cache(response, legacyId: legacy?['id'] as String?);
    try {
      await _repository.synchronize();
    } on ApiException {
      /* Conserva la sesión y la caché si falla la sincronización. */
    }
    return profile;
  }

  Future<UserProfile> register({
    required String username,
    required String email,
    required String name,
    required int age,
    bool isTeacher = false,
    required String password,
  }) async {
    await _api.initialize();
    final legacy = await _db.legacyAccount(username, password);
    final response = Map<String, dynamic>.from(
      await _api.publicJson('POST', '/auth/register', {
            'username': username.trim(),
            'email': email.trim(),
            'name': name.trim(),
            'age': age,
            'is_teacher': isTeacher,
            'password': password,
          })
          as Map,
    );
    await _api.acceptSession(response);
    final profile = await _cache(response, legacyId: legacy?['id'] as String?);
    try {
      await _repository.synchronize();
    } on ApiException {
      /* Se reintentará desde Home. */
    }
    return profile;
  }

  Future<UserProfile> updateProfile(String name, int age) async {
    final data = await _api.json(
      'PUT',
      '/auth/me',
      data: {'name': name, 'age': age},
    );
    return _cache({'profile': data});
  }

  /// Mantiene sincronizado el rol docente en la caché local para que el
  /// menú de Inicio muestre «Perfil docente» sin esperar otra consulta.
  Future<void> cacheTeacherRole(bool isTeacher) async {
    try {
      await _storage.initialize();
      final profile = _storage.getUserProfile();
      if (profile == null || profile.isTeacher == isTeacher) return;
      await _storage.saveUserProfile(profile.copyWith(isTeacher: isTeacher));
    } catch (_) {
      // El panel volverá a consultar el rol en la siguiente apertura.
    }
  }

  Future<void> logout() async {
    try {
      if (_api.hasSession) await _api.json('POST', '/auth/logout');
    } on ApiException {
      /* La salida local sigue siendo posible sin conexión. */
    } finally {
      await _api.clearSession();
      await _storage.clearSession();
    }
  }

  Future<void> deleteAccount() async {
    final id = _api.userId;
    await _api.json('DELETE', '/auth/me');
    try {
      if (id != null) {
        await ScreeningProgressService(storage: _storage).clearFor(userId: id);
        await _db.deleteUserAccount(id);
        await const PracticeProgressService().clearFor(id);
      }
    } finally {
      await _api.clearSession();
      await _storage.clearSession();
    }
  }

  Future<void> requestPasswordReset(String email) async {
    await _api.publicJson('POST', '/auth/password/reset/request', {
      'email': email.trim(),
    });
  }

  Future<void> resetPassword(String token, String password) async {
    await _api.publicJson('POST', '/auth/password/reset/confirm', {
      'token': token.trim(),
      'password': password,
    });
  }
}
