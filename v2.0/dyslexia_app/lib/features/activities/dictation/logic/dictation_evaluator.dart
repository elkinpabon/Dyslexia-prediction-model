/// Lógica pura del Dictado Auditivo (sin Flutter).
///
/// Palabras de dificultad progresiva y validación ortográfica mediante
/// similitud de cadenas (distancia de Levenshtein, PLN básico).
class DictationEvaluator {
  /// Total de rondas de la actividad.
  static const int totalRounds = 10;

  /// Umbral de precisión para considerar la ronda superada.
  static const double successThreshold = 0.7;

  /// Palabras para dictado (dificultad progresiva por longitud).
  static const List<String> words = [
    'sol', // 3 letras
    'casa', // 4 letras
    'mesa', // 4 letras
    'libro', // 5 letras
    'perro', // 5 letras
    'escuela', // 7 letras
    'ventana', // 7 letras
    'computadora', // 11 letras
    'bicicleta', // 9 letras
    'mariposa', // 8 letras
  ];

  /// Palabra objetivo de la ronda dada (1-based).
  static String wordForRound(int round) => words[round - 1];

  /// PLN: distancia de Levenshtein para validar ortografía.
  static int levenshteinDistance(String s1, String s2) {
    if (s1 == s2) return 0;
    if (s1.isEmpty) return s2.length;
    if (s2.isEmpty) return s1.length;

    final d = List.generate(
      s1.length + 1,
      (i) => List.filled(s2.length + 1, 0),
    );

    for (var i = 0; i <= s1.length; i++) {
      d[i][0] = i;
    }
    for (var j = 0; j <= s2.length; j++) {
      d[0][j] = j;
    }

    for (var i = 1; i <= s1.length; i++) {
      for (var j = 1; j <= s2.length; j++) {
        final cost = s1[i - 1] == s2[j - 1] ? 0 : 1;
        d[i][j] = [
          d[i - 1][j] + 1,
          d[i][j - 1] + 1,
          d[i - 1][j - 1] + cost,
        ].reduce((a, b) => a < b ? a : b);
      }
    }

    return d[s1.length][s2.length];
  }

  /// Calcula hits y misses basados en similitud con la palabra objetivo.
  static ({int hits, int misses}) evaluate({
    required String userInput,
    required String targetWord,
  }) {
    final distance = levenshteinDistance(userInput, targetWord);
    final maxLen = targetWord.length > userInput.length
        ? targetWord.length
        : userInput.length;
    return (hits: maxLen - distance, misses: distance);
  }

  /// Similitud normalizada entre lo escrito y la palabra dictada, de 0 a 1:
  /// uno menos la distancia de edición dividida para la longitud de la cadena
  /// más larga. Se divide para la más larga y no para la palabra objetivo
  /// porque, de lo contrario, las letras de sobra no restarían: «solxx» por
  /// «sol» saldría con el 100 %.
  static double accuracyFor({
    required String userInput,
    required String targetWord,
  }) {
    final maxLen = targetWord.length > userInput.length
        ? targetWord.length
        : userInput.length;
    if (targetWord.isEmpty || maxLen == 0) return 0.0;
    return 1 - levenshteinDistance(userInput, targetWord) / maxLen;
  }
}
