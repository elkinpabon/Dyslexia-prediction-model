import 'round_data.dart';

/// Progreso de un test de cribado en curso.
///
/// Se persiste tras cada tarea completada: si la app se cierra o la
/// tablet se apaga a mitad del test, el niño puede continuar donde quedó
/// en lugar de perder el esfuerzo (el test dura ~15 minutos).
class ScreeningProgress {
  final String userId;
  final String childId;

  /// Índice (0-based) de la siguiente tarea a realizar.
  final int nextTask;

  /// Rondas ya completadas, en orden.
  final List<RoundData> rounds;

  /// Segundos de test acumulados (para que el cronómetro continúe).
  final int elapsedSeconds;
  final DateTime savedAt;

  const ScreeningProgress({
    required this.userId,
    required this.childId,
    required this.nextTask,
    required this.rounds,
    required this.elapsedSeconds,
    required this.savedAt,
  });

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'childId': childId,
        'nextTask': nextTask,
        'rounds': rounds.map((r) => r.toJson()).toList(),
        'elapsedSeconds': elapsedSeconds,
        'savedAt': savedAt.toIso8601String(),
      };

  factory ScreeningProgress.fromJson(Map<String, dynamic> json) =>
      ScreeningProgress(
        userId: json['userId'] as String,
        childId: json['childId'] as String,
        nextTask: json['nextTask'] as int,
        rounds: (json['rounds'] as List)
            .map((r) => RoundData.fromJson(r as Map<String, dynamic>))
            .toList(),
        elapsedSeconds: json['elapsedSeconds'] as int,
        savedAt: DateTime.parse(json['savedAt'] as String),
      );

  /// Un progreso más viejo que [maxAge] no debe reanudarse: las
  /// condiciones del niño ya no son comparables entre sesiones lejanas.
  bool isExpired(Duration maxAge) =>
      DateTime.now().difference(savedAt) > maxAge;
}
