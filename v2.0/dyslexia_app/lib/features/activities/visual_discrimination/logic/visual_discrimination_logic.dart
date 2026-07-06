import 'dart:math';

/// Especificación inmutable de una ronda de discriminación visual:
/// la letra objetivo, la lista de letras del grid (ya mezcladas),
/// los índices correctos y el lado del grid (grid cuadrado).
class VisualRoundSpec {
  final String targetLetter;
  final List<String> letters;
  final Set<int> correctIndices;
  final int gridSize;

  const VisualRoundSpec({
    required this.targetLetter,
    required this.letters,
    required this.correctIndices,
    required this.gridSize,
  });
}

/// Lógica pura (sin Flutter) de la actividad de Discriminación Visual.
///
/// Genera grids de letras confundibles (b/d/p/q, m/n/u…) con dificultad
/// progresiva: el grid crece de 3x3 a 6x6 según la ronda. Testeable de
/// forma aislada pasando un [Random] con semilla.
class VisualDiscriminationLogic {
  static const int totalRounds = 10;

  /// Proporción mínima y máxima de letras objetivo dentro del grid.
  static const double _minTargetRatio = 0.2;
  static const double _extraTargetRatio = 0.2;

  /// Probabilidad de aceptar un distractor igual al objetivo
  /// (mantiene el comportamiento del algoritmo original).
  static const double _duplicateTargetChance = 0.1;

  /// Umbral de selecciones (proporción del grid) que fuerza fin de ronda.
  static const double _maxSelectionRatio = 0.8;

  /// Grupos de letras visualmente confundibles (clave en dislexia).
  static const List<List<String>> confusableGroups = [
    ['b', 'd', 'p', 'q'], // Grupo 1: Rotaciones
    ['m', 'n', 'u'], // Grupo 2: Similar forma
    ['a', 'e', 'o'], // Grupo 3: Vocales redondas
    ['f', 't', 'l'], // Grupo 4: Verticales
    ['s', 'z', '5'], // Grupo 5: Curvas similares
  ];

  final Random _random;

  VisualDiscriminationLogic({Random? random}) : _random = random ?? Random();

  /// Tamaño de grid progresivo: 3x3(9), 4x4(16), 5x5(25), 6x6(36).
  int gridSizeForRound(int round) {
    if (round <= 3) return 3;
    if (round <= 6) return 4;
    if (round <= 8) return 5;
    return 6;
  }

  /// Genera la ronda [round] (1-indexada) con el mismo algoritmo original.
  VisualRoundSpec generateRound(int round) {
    final confusableGroup = confusableGroups[round % confusableGroups.length];
    final targetLetter =
        confusableGroup[_random.nextInt(confusableGroup.length)];

    final gridSize = gridSizeForRound(round);
    final totalTiles = gridSize * gridSize;

    // Cuántas letras objetivo incluir (20-40% del grid).
    final targetCount =
        (totalTiles * (_minTargetRatio + _random.nextDouble() * _extraTargetRatio))
            .round();

    final letters = <String>[];
    for (int i = 0; i < targetCount; i++) {
      letters.add(targetLetter);
    }

    // Rellenar con distractores del mismo grupo.
    while (letters.length < totalTiles) {
      final distractor =
          confusableGroup[_random.nextInt(confusableGroup.length)];
      if (distractor != targetLetter ||
          _random.nextDouble() < _duplicateTargetChance) {
        letters.add(distractor);
      }
    }

    letters.shuffle(_random);

    final correctIndices = <int>{};
    for (int i = 0; i < letters.length; i++) {
      if (letters[i] == targetLetter) {
        correctIndices.add(i);
      }
    }

    return VisualRoundSpec(
      targetLetter: targetLetter,
      letters: letters,
      correctIndices: correctIndices,
      gridSize: gridSize,
    );
  }

  /// La ronda termina al encontrar todas las letras objetivo o al superar
  /// el 80% de selecciones del grid.
  static bool isRoundComplete({
    required Set<int> selected,
    required Set<int> correct,
    required int totalTiles,
  }) {
    return selected.containsAll(correct) ||
        selected.length >= totalTiles * _maxSelectionRatio;
  }
}
