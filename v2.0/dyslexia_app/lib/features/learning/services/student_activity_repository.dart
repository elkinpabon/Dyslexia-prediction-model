import 'dart:convert';

import '../../../data/services/api_exception.dart';
import '../../../data/services/auth/secure_session_store.dart';
import '../../../data/services/auth/student_session_client.dart';
import '../models/student_activity.dart';

class StudentActivityRepository {
  StudentActivityRepository({
    StudentSessionClient? client,
    SessionTokenStore? cache,
  }) : _client = client ?? StudentSessionClient.shared,
       _cache = cache ?? SecureSessionStore(key: 'student_activity_v1');

  final StudentSessionClient _client;
  final SessionTokenStore _cache;
  Future<void> _writes = Future.value();

  Future<StudentActivity?> _read() async {
    await _writes;
    final raw = await _cache.read();
    if (raw == null) return null;
    return StudentActivity.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> save(StudentActivity activity) {
    final write = _writes.then(
      (_) => _cache.write(jsonEncode(activity.toJson())),
    );
    _writes = write.catchError((Object _) {});
    return write;
  }

  Future<StudentActivity> _merge(Map<String, dynamic> data) async {
    final remote = StudentActivity.fromJson(data);
    final local = await _read();
    if (!remote.submitted &&
        local?.id == remote.id &&
        local!.rounds.length > remote.rounds.length) {
      final localRounds = local.progress['rounds'] as List;
      final remoteRounds = remote.progress['rounds'] as List;
      if (jsonEncode(localRounds.take(remoteRounds.length).toList()) ==
          jsonEncode(remoteRounds)) {
        return remote.withProgress(local.rounds, local.elapsedSeconds);
      }
    }
    await save(remote);
    return remote;
  }

  Future<StudentActivity> redeem(String code) async =>
      _merge(await _client.redeem(code));

  Future<StudentActivity> restore() async {
    try {
      return await _merge(await _client.json('GET', '/session'));
    } on ApiException catch (error) {
      final local = await _read();
      if (local != null && error.statusCode == null) return local;
      rethrow;
    }
  }

  Future<StudentActivity> start() async =>
      _merge(await _client.json('POST', '/start'));

  Future<void> sync(StudentActivity activity) async {
    await _client.json('PUT', '/progress', data: activity.progress);
  }

  Future<void> submit(StudentActivity activity) async {
    await _client.json('POST', '/submit', data: activity.progress);
  }

  Future<void> clear({bool keepProgress = false}) async {
    await _writes;
    await _client.clear();
    if (!keepProgress) await _cache.clear();
  }
}
