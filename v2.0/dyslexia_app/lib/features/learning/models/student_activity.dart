import '../../../data/models/round_data.dart';

class StudentActivity {
  final String id;
  final String activity;
  final int expectedRounds;
  final int elapsedSeconds;
  final bool started;
  final bool submitted;
  final List<RoundData> rounds;

  const StudentActivity({
    required this.id,
    required this.activity,
    required this.expectedRounds,
    required this.elapsedSeconds,
    required this.started,
    required this.submitted,
    required this.rounds,
  });

  factory StudentActivity.fromJson(Map<String, dynamic> json) =>
      StudentActivity(
        id: json['id'] as String,
        activity: json['activity'] as String,
        expectedRounds: json['expected_rounds'] as int,
        elapsedSeconds: json['elapsed_seconds'] as int,
        started: json['started'] == true,
        submitted: json['submitted'] == true,
        rounds: [
          for (final row in json['rounds'] as List)
            RoundData(
              roundNumber: row['round_number'] as int,
              taskNumber: row['task_number'] as int?,
              clicks: row['clicks'] as int,
              hits: row['hits'] as int,
              misses: row['misses'] as int,
              score: row['score'] as int,
              accuracy: row['clicks'] == 0
                  ? 0
                  : (row['hits'] as int) / (row['clicks'] as int),
              missrate: row['clicks'] == 0
                  ? 0
                  : (row['misses'] as int) / (row['clicks'] as int),
              timestamp: DateTime.fromMillisecondsSinceEpoch(0),
            ),
        ],
      );

  Map<String, dynamic> get progress => {
    'elapsed_seconds': elapsedSeconds,
    'rounds': [
      for (final round in rounds)
        {
          'round_number': round.roundNumber,
          if (round.taskNumber != null) 'task_number': round.taskNumber,
          'clicks': round.clicks,
          'hits': round.hits,
          'misses': round.misses,
          'score': round.score,
        },
    ],
  };

  Map<String, dynamic> toJson() => {
    'id': id,
    'activity': activity,
    'expected_rounds': expectedRounds,
    'started': started,
    'submitted': submitted,
    ...progress,
  };

  StudentActivity withProgress(List<RoundData> updated, int elapsed) =>
      StudentActivity(
        id: id,
        activity: activity,
        expectedRounds: expectedRounds,
        elapsedSeconds: elapsed,
        started: started,
        submitted: submitted,
        rounds: List.unmodifiable(updated),
      );
}
