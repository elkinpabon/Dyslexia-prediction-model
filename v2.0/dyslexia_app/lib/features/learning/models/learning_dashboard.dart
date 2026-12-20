class LearningOption {
  final String id;
  final String name;
  const LearningOption(this.id, this.name);

  factory LearningOption.fromJson(Map<String, dynamic> json) =>
      LearningOption(json['id'] as String, json['name'] as String);
}

class LearningAssignment {
  final String id;
  final String activityName;
  final String status;
  final int completedRounds;
  final int expectedRounds;
  final DateTime? updatedAt;

  LearningAssignment.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      activityName = json['activity_name'] as String,
      status = json['status'] as String,
      completedRounds = json['completed_rounds'] as int,
      expectedRounds = json['expected_rounds'] as int,
      updatedAt = DateTime.tryParse(
        json['updated_at'] as String? ?? '',
      )?.toLocal();

  String get statusLabel => switch (status) {
    'assigned' => 'Por iniciar',
    'in_progress' => 'En curso',
    'stale' => 'Sin actualización',
    'pending_result' => 'Pendiente de resultado',
    'completed' => 'Finalizada',
    _ => 'Estado no disponible',
  };

  bool get canOpen =>
      status == 'assigned' || status == 'in_progress' || status == 'stale';
}

class LearningStudent {
  final String id;
  final String name;
  final String? classroomId;
  final LearningAssignment? assignment;

  LearningStudent.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      name = json['name'] as String,
      classroomId = json['classroom_id'] as String?,
      assignment = json['assignment'] == null
          ? null
          : LearningAssignment.fromJson(
              json['assignment'] as Map<String, dynamic>,
            );
}

class LearningHistoryEntry {
  final LearningAssignment assignment;
  final String? risk;
  final String? recommendation;

  LearningHistoryEntry.fromJson(Map<String, dynamic> json)
    : assignment = LearningAssignment.fromJson(json),
      risk = (json['result'] as Map?)?['risk_level'] as String?,
      recommendation = (json['result'] as Map?)?['recommendation'] as String?;
}

class LearningDashboard {
  final bool isTeacher;
  final List<LearningOption> classrooms;
  final List<LearningOption> activities;
  final List<LearningStudent> students;

  LearningDashboard.fromJson(Map<String, dynamic> json)
    : isTeacher = json['is_teacher'] == true,
      classrooms = (json['classrooms'] as List)
          .cast<Map<String, dynamic>>()
          .map(LearningOption.fromJson)
          .toList(),
      activities = (json['activities'] as List)
          .cast<Map<String, dynamic>>()
          .map(LearningOption.fromJson)
          .toList(),
      students = (json['students'] as List)
          .cast<Map<String, dynamic>>()
          .map(LearningStudent.fromJson)
          .toList();
}
