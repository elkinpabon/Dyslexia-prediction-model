/// Frase de una ronda: palabras y los índices de las mal escritas.
class SpellingSentence {
  final List<String> words;
  final Set<int> errorIndices;

  const SpellingSentence({required this.words, required this.errorIndices});
}

/// Resultado de evaluar las palabras marcadas por el niño.
class SpellingEvaluation {
  /// Palabras mal escritas correctamente identificadas.
  final int hits;

  /// Falsos positivos: palabras correctas marcadas como incorrectas.
  final int falsePositives;

  /// Total de errores reales en la frase.
  final int totalErrors;

  const SpellingEvaluation({
    required this.hits,
    required this.falsePositives,
    required this.totalErrors,
  });

  /// Precisión sobre los errores reales (1.0 si la frase no tenía errores).
  double get accuracy => totalErrors == 0 ? 1.0 : hits / totalErrors;

  bool get isSuccess => accuracy >= SpeedRoundsLogic.successThreshold;
}

/// Lógica pura (sin Flutter) de la actividad de Detección de Errores
/// Ortográficos (PLOS ONE - Dyspector). Mantiene el banco de frases
/// original, incluidas las frases de control sin errores.
class SpeedRoundsLogic {
  static const int totalRounds = 10;

  /// Umbral de precisión para considerar la ronda un éxito.
  static const double successThreshold = 0.7;

  /// Frases con errores ortográficos para cada ronda.
  static const List<SpellingSentence> sentences = [
    SpellingSentence(
      words: ['El', 'sol', 'briya', 'en', 'el', 'cielo', 'azul'],
      errorIndices: {2}, // briya → brilla
    ),
    SpellingSentence(
      words: ['Los', 'pajaros', 'cantan', 'en', 'el', 'arbol'],
      errorIndices: {1, 5}, // pajaros → pájaros, arbol → árbol
    ),
    SpellingSentence(
      words: ['Me', 'gusta', 'jugar', 'con', 'mi', 'perro', 'fiel'],
      errorIndices: {}, // Sin errores (control)
    ),
    SpellingSentence(
      words: ['La', 'escuela', 'es', 'muy', 'grande', 'y', 'ermosa'],
      errorIndices: {6}, // ermosa → hermosa
    ),
    SpellingSentence(
      words: ['Voy', 'a', 'comer', 'frutas', 'y', 'verduras', 'frescas'],
      errorIndices: {}, // Sin errores (control)
    ),
    SpellingSentence(
      words: ['El', 'niño', 'corre', 'rapido', 'por', 'el', 'parque'],
      errorIndices: {3}, // rapido → rápido
    ),
    SpellingSentence(
      words: ['Las', 'flores', 'del', 'jardin', 'son', 'muy', 'bonitas'],
      errorIndices: {3}, // jardin → jardín
    ),
    SpellingSentence(
      words: ['Mi', 'mamá', 'cosina', 'delicioso', 'todos', 'los', 'dias'],
      errorIndices: {2, 6}, // cosina → cocina, dias → días
    ),
    SpellingSentence(
      words: ['Leo', 'libros', 'interesantes', 'en', 'la', 'biblioteca'],
      errorIndices: {}, // Sin errores (control)
    ),
    SpellingSentence(
      words: ['El', 'agua', 'del', 'rio', 'esta', 'muy', 'fria', 'hoy'],
      errorIndices: {3, 4, 6}, // rio → río, esta → está, fria → fría
    ),
  ];

  /// Frase de la ronda [round] (1-indexada).
  SpellingSentence sentenceFor(int round) => sentences[round - 1];

  /// Evalúa las palabras marcadas contra los errores reales de la frase.
  static SpellingEvaluation evaluate({
    required Set<int> tappedIndices,
    required SpellingSentence sentence,
  }) {
    return SpellingEvaluation(
      hits: tappedIndices.intersection(sentence.errorIndices).length,
      falsePositives: tappedIndices.difference(sentence.errorIndices).length,
      totalErrors: sentence.errorIndices.length,
    );
  }
}
