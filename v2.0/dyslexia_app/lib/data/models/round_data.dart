/// Modelo para datos de una ronda individual (basado en dataset)
class RoundData {
  final int roundNumber;

  /// Tarea del banco de cribado (1-based) cuando se presentó en otro orden.
  final int? taskNumber;
  final int clicks;
  final int hits;
  final int misses;
  final int score;
  final double accuracy;
  final double missrate;

  /// Tiempo de reacción medio del intento (ms), o null si no se midió.
  ///
  /// El modelo ML actual no lo consume, pero se persiste desde ya: la
  /// velocidad de procesamiento es una señal clave en cribado de dislexia
  /// y este dato construye el dataset propio para reentrenamientos futuros.
  final int? avgReactionMs;
  final DateTime timestamp;

  RoundData({
    required this.roundNumber,
    this.taskNumber,
    required this.clicks,
    required this.hits,
    required this.misses,
    required this.score,
    required this.accuracy,
    required this.missrate,
    this.avgReactionMs,
    required this.timestamp,
  });

  /// Las rondas anteriores al orden aleatorio seguían el orden del banco.
  int get taskId => taskNumber ?? roundNumber;

  Map<String, dynamic> toJson() => {
    'round_number': roundNumber,
    if (taskNumber != null) 'task_number': taskNumber,
    'clicks': clicks,
    'hits': hits,
    'misses': misses,
    'score': score,
    'accuracy': accuracy,
    'missrate': missrate,
    'avg_reaction_ms': avgReactionMs,
    'timestamp': timestamp.toIso8601String(),
  };

  factory RoundData.fromJson(Map<String, dynamic> json) => RoundData(
    roundNumber: json['round_number'],
    taskNumber: json['task_number'],
    clicks: json['clicks'],
    hits: json['hits'],
    misses: json['misses'],
    score: json['score'],
    accuracy: json['accuracy'],
    missrate: json['missrate'],
    avgReactionMs: json['avg_reaction_ms'],
    timestamp: DateTime.parse(json['timestamp']),
  );

  /// Calcular desde datos brutos
  factory RoundData.calculate({
    required int roundNumber,
    int? taskNumber,
    required int clicks,
    required int hits,
    required int misses,
    int? avgReactionMs,
  }) {
    final score = hits;
    // P1: Corregir fórmula de accuracy para que accuracy + missrate = 1.0
    final totalResponses = hits + misses;
    final accuracy = totalResponses > 0 ? hits / totalResponses : 0.0;
    final missrate = totalResponses > 0 ? misses / totalResponses : 0.0;

    return RoundData(
      roundNumber: roundNumber,
      taskNumber: taskNumber,
      clicks: clicks,
      hits: hits,
      misses: misses,
      score: score,
      accuracy: accuracy,
      missrate: missrate,
      avgReactionMs: avgReactionMs,
      timestamp: DateTime.now(),
    );
  }
}

/// Resultado completo de una actividad con 10 rondas
class ActivityRoundResult {
  final String activityId;
  final String activityName;
  final String? childId;
  final List<RoundData> rounds;
  final DateTime startTime;
  final DateTime endTime;
  final Duration totalDuration;

  ActivityRoundResult({
    required this.activityId,
    required this.activityName,
    this.childId,
    required this.rounds,
    required this.startTime,
    required this.endTime,
    required this.totalDuration,
  });

  /// Mismas rondas en el orden del banco de tareas, que es el que esperan el
  /// modelo y el historial, sin importar cómo se presentaron.
  ActivityRoundResult inTaskOrder() => ActivityRoundResult(
    activityId: activityId,
    activityName: activityName,
    childId: childId,
    rounds: [
      for (final round in [
        ...rounds,
      ]..sort((a, b) => a.taskId.compareTo(b.taskId)))
        RoundData(
          roundNumber: round.taskId,
          clicks: round.clicks,
          hits: round.hits,
          misses: round.misses,
          score: round.score,
          accuracy: round.accuracy,
          missrate: round.missrate,
          avgReactionMs: round.avgReactionMs,
          timestamp: round.timestamp,
        ),
    ],
    startTime: startTime,
    endTime: endTime,
    totalDuration: totalDuration,
  );

  // Estadísticas agregadas
  int get totalClicks => rounds.fold(0, (sum, r) => sum + r.clicks);
  int get totalHits => rounds.fold(0, (sum, r) => sum + r.hits);
  int get totalMisses => rounds.fold(0, (sum, r) => sum + r.misses);
  int get totalScore => rounds.fold(0, (sum, r) => sum + r.score);

  double get averageAccuracy => rounds.isNotEmpty
      ? rounds.map((r) => r.accuracy).reduce((a, b) => a + b) / rounds.length
      : 0.0;

  double get averageMissrate => rounds.isNotEmpty
      ? rounds.map((r) => r.missrate).reduce((a, b) => a + b) / rounds.length
      : 0.0;

  Map<String, dynamic> toJson() => {
    'activity_id': activityId,
    'activity_name': activityName,
    'child_id': childId,
    'rounds': rounds.map((r) => r.toJson()).toList(),
    'start_time': startTime.toIso8601String(),
    'end_time': endTime.toIso8601String(),
    'total_duration_seconds': totalDuration.inSeconds,
    'total_clicks': totalClicks,
    'total_hits': totalHits,
    'total_misses': totalMisses,
    'total_score': totalScore,
    'average_accuracy': averageAccuracy,
    'average_missrate': averageMissrate,
  };

  factory ActivityRoundResult.fromJson(Map<String, dynamic> json) =>
      ActivityRoundResult(
        activityId: json['activity_id'],
        activityName: json['activity_name'],
        childId: json['child_id'],
        rounds: (json['rounds'] as List)
            .map((r) => RoundData.fromJson(r))
            .toList(),
        startTime: DateTime.parse(json['start_time']),
        endTime: DateTime.parse(json['end_time']),
        totalDuration: Duration(seconds: json['total_duration_seconds']),
      );
}
