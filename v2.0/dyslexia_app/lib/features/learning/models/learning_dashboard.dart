class LearningOption {
  final String id;
  final String name;

  /// Rondas de la actividad; solo llega en el catálogo de actividades.
  final int? rounds;
  const LearningOption(this.id, this.name, {this.rounds});

  factory LearningOption.fromJson(Map<String, dynamic> json) => LearningOption(
    json['id'] as String,
    json['name'] as String,
    rounds: json['rounds'] as int?,
  );
}

class LearningAssignment {
  final String id;

  /// Identificador de la actividad (`screening_test`, `audio_dictation`…).
  final String? activity;
  final String activityName;
  final String status;
  final int completedRounds;
  final int expectedRounds;
  final DateTime? updatedAt;

  /// Vencimiento del código vigente, si hay uno sin usar.
  final DateTime? codeExpiresAt;

  LearningAssignment.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      activity = json['activity'] as String?,
      activityName = json['activity_name'] as String,
      status = json['status'] as String,
      completedRounds = json['completed_rounds'] as int,
      expectedRounds = json['expected_rounds'] as int,
      updatedAt = DateTime.tryParse(
        json['updated_at'] as String? ?? '',
      )?.toLocal(),
      codeExpiresAt = DateTime.tryParse(
        json['code_expires_at'] as String? ?? '',
      )?.toLocal();

  String get statusLabel => switch (status) {
    'assigned' => 'Por iniciar',
    'in_progress' => 'En curso',
    'stale' => 'En pausa',
    'pending_result' => 'Pendiente de resultado',
    'completed' => 'Finalizada',
    _ => 'Estado no disponible',
  };

  bool get canOpen =>
      status == 'assigned' || status == 'in_progress' || status == 'stale';

  /// Ya empezó y falta terminarla: el estudiante continúa donde quedó.
  bool get canResume => status == 'in_progress' || status == 'stale';

  /// Hubo avance hace menos de dos minutos: puede seguir abierta en otro
  /// dispositivo.
  bool get isLive => status == 'in_progress';

  bool get isScreening => activity == 'screening_test';

  /// «tareas» en la prueba de cribado, «rondas» en los juegos.
  String get unit => isScreening ? 'tareas' : 'rondas';

  /// Ronda en la que continúa el estudiante (1-based).
  int get nextRound =>
      completedRounds < expectedRounds ? completedRounds + 1 : expectedRounds;

  double get progress => expectedRounds <= 0
      ? 0
      : (completedRounds / expectedRounds).clamp(0.0, 1.0);
}

class LearningStudent {
  final String id;
  final String name;
  final int? age;
  final String? classroomId;
  final LearningAssignment? assignment;

  LearningStudent.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      name = json['name'] as String,
      age = json['age'] as int?,
      classroomId = json['classroom_id'] as String?,
      assignment = json['assignment'] == null
          ? null
          : LearningAssignment.fromJson(
              json['assignment'] as Map<String, dynamic>,
            );
}

/// Código temporal con el que el estudiante abre su actividad.
class StudentCode {
  final String code;
  final DateTime? expiresAt;
  const StudentCode(this.code, this.expiresAt);

  factory StudentCode.fromJson(Map<dynamic, dynamic> json) => StudentCode(
    json['code'] as String,
    DateTime.tryParse(json['expires_at'] as String? ?? '')?.toLocal(),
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
