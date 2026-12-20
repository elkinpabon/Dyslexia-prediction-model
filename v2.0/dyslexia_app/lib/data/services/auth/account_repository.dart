import 'dart:convert';
import 'dart:math';

import '../../models/child_profile.dart';
import '../api_exception.dart';
import '../db/database_service.dart';
import 'mobile_api_client.dart';

/// Perfiles remotos y caché local. La propiedad de los datos la decide el servidor.
class AccountRepository {
  static final AccountRepository _instance = AccountRepository._();
  factory AccountRepository() => _instance;
  AccountRepository._() : _api = MobileApiClient(), _db = DatabaseService();
  AccountRepository.forTesting({
    required MobileApiClient api,
    required DatabaseService database,
  }) : _api = api,
       _db = database;

  final MobileApiClient _api;
  final DatabaseService _db;
  final Map<String, Future<void>> _syncing = {};
  final Map<String, String> _pendingCreates = {};
  String? lastSyncWarning;

  String _owner([String? expected]) {
    final id = _api.userId;
    if (id == null || (expected != null && expected != id)) {
      throw const ApiException(
        'Inicia sesión con la cuenta correspondiente.',
        statusCode: 401,
      );
    }
    return id;
  }

  Map<String, dynamic> _payload({
    required String name,
    required int age,
    required String gender,
    required bool nativeLang,
    required bool otherLang,
    required bool consent,
    DateTime? dateOfBirth,
    String? notes,
  }) => {
    'name': name,
    'age': age,
    'gender': gender,
    'native_lang': nativeLang,
    'other_lang': otherLang,
    'consent': consent,
    'notes': notes,
    'birth_date': dateOfBirth?.toIso8601String().substring(0, 10),
  };

  Map<String, dynamic> _childPayload(ChildProfile child) => _payload(
    name: child.name,
    age: child.age,
    gender: child.gender,
    nativeLang: child.nativeLang,
    otherLang: child.otherLang,
    consent: child.consent,
    dateOfBirth: child.dateOfBirth,
    notes: child.notes,
  );

  Future<String> ensureChildSynced(String childId) async {
    final owner = _owner();
    final child = await _db.getChildById(childId);
    if (child == null || child.tutorId != owner) {
      throw const ApiException('Perfil no encontrado.');
    }
    final remoteId = await _db.getRemoteChildId(childId);
    if (remoteId != null) return remoteId;
    final remote = Map<String, dynamic>.from(
      await _api.json(
            'POST',
            '/mobile/children',
            data: {..._childPayload(child), 'client_id': child.id},
          )
          as Map,
    );
    _owner(owner);
    await _db.cacheRemoteChild(owner, remote);
    return remote['id'] as String;
  }

  Future<void> synchronize() async {
    final owner = _owner();
    final pending = _syncing[owner];
    if (pending != null) return pending;
    final work = _sync(owner);
    _syncing[owner] = work;
    try {
      await work;
    } finally {
      _syncing.remove(owner);
    }
  }

  Future<void> _sync(String owner) async {
    lastSyncWarning = null;
    final local = await _db.getChildrenByTutor(owner);
    for (final child in local) {
      _owner(owner);
      if (await _db.getRemoteChildId(child.id) == null) {
        try {
          await ensureChildSynced(child.id);
        } on ApiException catch (error) {
          if (error.statusCode != 400) rethrow;
          lastSyncWarning =
              'Algunos perfiles necesitan revisar sus datos o confirmar el consentimiento para sincronizarse.';
        }
      }
    }
    final children = await _api.json('GET', '/mobile/children') as List;
    _owner(owner);
    final remoteIds = <String>{};
    for (final raw in children) {
      final child = Map<String, dynamic>.from(raw as Map);
      if (child['user_id'] != owner) {
        throw const ApiException('Respuesta de perfiles no válida.');
      }
      remoteIds.add(child['id'] as String);
      await _db.cacheRemoteChild(owner, child);
    }
    await _db.removeDeletedRemoteChildren(owner, remoteIds);
    for (var offset = 0; ; offset += 200) {
      final results =
          await _api.json('GET', '/mobile/results?offset=$offset&limit=200')
              as List;
      _owner(owner);
      if (results.any((row) => row['user_id'] != owner)) {
        throw const ApiException('Respuesta de historial no válida.');
      }
      await _db.cacheRemoteResults(owner, results);
      if (results.length < 200) break;
    }
  }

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
    String? classroomId,
  }) async {
    final owner = _owner(tutorId);
    final data = {
      ..._payload(
        name: name,
        age: age,
        gender: gender,
        nativeLang: nativeLang,
        otherLang: otherLang,
        consent: consent,
        dateOfBirth: dateOfBirth,
        notes: notes,
      ),
      if (classroomId != null) 'classroom_id': classroomId,
    };
    final key = '$owner:${jsonEncode(data)}';
    final clientId = _pendingCreates.putIfAbsent(
      key,
      () =>
          'create_${DateTime.now().microsecondsSinceEpoch}_${Random.secure().nextInt(0x7fffffff)}',
    );
    final remote = Map<String, dynamic>.from(
      await _api.json(
            'POST',
            '/mobile/children',
            data: {...data, 'client_id': clientId},
          )
          as Map,
    );
    _owner(owner);
    await _db.cacheRemoteChild(owner, remote);
    _pendingCreates.remove(key);
    return _db.getChildById(remote['id'] as String);
  }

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
    final owner = _owner();
    final data = _payload(
      name: name,
      age: age,
      gender: gender,
      nativeLang: nativeLang,
      otherLang: otherLang,
      consent: consent,
      dateOfBirth: dateOfBirth,
      notes: notes,
    );
    var remoteId = await _db.getRemoteChildId(childId);
    final child = await _db.getChildById(childId);
    if (child == null || child.tutorId != owner) {
      throw const ApiException('Perfil no encontrado.');
    }
    if (remoteId == null) {
      final created = Map<String, dynamic>.from(
        await _api.json(
              'POST',
              '/mobile/children',
              data: {...data, 'client_id': child.id},
            )
            as Map,
      );
      await _db.cacheRemoteChild(owner, created);
      remoteId = created['id'] as String;
    }
    final remote = Map<String, dynamic>.from(
      await _api.json('PUT', '/mobile/children/$remoteId', data: data) as Map,
    );
    _owner(owner);
    await _db.cacheRemoteChild(owner, remote);
    return true;
  }

  Future<bool> deleteChild(String childId) async {
    final owner = _owner();
    final child = await _db.getChildById(childId);
    if (child == null || child.tutorId != owner) return false;
    final remoteId = await _db.getRemoteChildId(childId);
    if (remoteId != null) {
      await _api.json('DELETE', '/mobile/children/$remoteId');
    }
    return _db.deleteChild(childId);
  }
}
