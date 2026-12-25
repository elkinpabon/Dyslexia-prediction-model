import 'dart:math';

import '../../../data/services/auth/mobile_api_client.dart';
import '../models/learning_dashboard.dart';

class LearningRepository {
  LearningRepository({MobileApiClient? client})
    : _client = client ?? MobileApiClient();
  final MobileApiClient _client;
  final _pending = <(String, String), String>{};

  Future<LearningDashboard> dashboard() async => LearningDashboard.fromJson(
    await _client.json('GET', '/learning/dashboard') as Map<String, dynamic>,
  );

  Future<void> enableTeacher() =>
      _client.json('PUT', '/learning/role', data: {'is_teacher': true});

  Future<void> createClassroom(String name) =>
      _client.json('POST', '/learning/classrooms', data: {'name': name});

  Future<void> enroll(String childId, String? classroomId) => _client.json(
    'PUT',
    '/learning/students/$childId/classroom',
    data: {'classroom_id': classroomId},
  );

  Future<void> assign(String childId, String activity) async {
    final key = (childId, activity);
    final id = _pending.putIfAbsent(key, () {
      final random = Random.secure();
      return '${DateTime.now().microsecondsSinceEpoch}_${random.nextInt(1 << 30)}';
    });
    await _client.json(
      'POST',
      '/learning/students/$childId/assignments',
      data: {'activity': activity, 'client_id': id},
    );
    _pending.remove(key);
  }

  Future<StudentCode> code(String assignmentId) async {
    final data =
        await _client.json('POST', '/learning/assignments/$assignmentId/code')
            as Map;
    return StudentCode.fromJson(data);
  }

  Future<void> cancel(String id) =>
      _client.json('DELETE', '/learning/assignments/$id');
  Future<void> evaluate(String id) =>
      _client.json('POST', '/learning/assignments/$id/evaluate');

  Future<List<LearningHistoryEntry>> history(String childId) async {
    final data =
        await _client.json('GET', '/learning/students/$childId/history')
            as List;
    return data
        .cast<Map<String, dynamic>>()
        .map(LearningHistoryEntry.fromJson)
        .toList();
  }
}
