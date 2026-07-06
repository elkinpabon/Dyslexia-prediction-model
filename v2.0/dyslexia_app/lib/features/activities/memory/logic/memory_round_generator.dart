import 'dart:math';

/// Lógica pura de la actividad de Memoria Secuencial (sin Flutter).
///
/// Genera secuencias de letras/números con longitud progresiva (3→8)
/// y evalúa la reproducción del niño posición por posición.
class MemoryRoundGenerator {
  /// Total de rondas de la actividad.
  static const int totalRounds = 10;

  /// Umbral de acierto para considerar la ronda superada.
  static const double successThreshold = 0.6;

  /// Elementos disponibles: letras mayúsculas y números.
  static const List<String> elements = [
    'A',
    'B',
    'C',
    'D',
    'E',
    'F',
    'G',
    'H',
    '2',
    '3',
    '4',
    '5',
    '6',
    '7',
    '8',
    '9',
  ];

  /// Longitud de secuencia por ronda (progresivo: 3→8).
  static const List<int> sequenceLengths = [3, 3, 4, 4, 5, 5, 6, 6, 7, 8];

  final Random _random;

  MemoryRoundGenerator({Random? random}) : _random = random ?? Random();

  /// Longitud objetivo para la ronda dada (1-based).
  int lengthForRound(int round) => sequenceLengths[round - 1];

  /// Genera la secuencia aleatoria a memorizar en la ronda dada (1-based).
  List<String> generateSequence(int round) => List.generate(
        lengthForRound(round),
        (_) => elements[_random.nextInt(elements.length)],
      );

  /// Evalúa la secuencia del usuario contra la objetivo, posición a posición.
  static ({int hits, int misses}) evaluate(
    List<String> target,
    List<String> user,
  ) {
    var hits = 0;
    var misses = 0;
    for (var i = 0; i < target.length; i++) {
      if (i < user.length && user[i] == target[i]) {
        hits++;
      } else {
        misses++;
      }
    }
    return (hits: hits, misses: misses);
  }
}
