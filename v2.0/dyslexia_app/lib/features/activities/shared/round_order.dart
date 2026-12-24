import 'dart:math';

/// Rondas 1..[total] mezcladas. Un mismo [attemptId] da siempre el mismo
/// orden, así al reanudar no se repite ni se omite ninguna.
List<int> shuffledRounds(int total, {String? attemptId}) {
  final seed = attemptId?.codeUnits.fold<int>(
    0,
    (hash, unit) => (hash * 31 + unit) & 0x3fffffff,
  );
  return List.generate(total, (index) => index + 1)..shuffle(Random(seed));
}
