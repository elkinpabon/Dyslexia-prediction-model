import 'dart:math';

/// Teclas del mosaico con el que el niño escribe la palabra dictada.
///
/// No es un abecedario completo: trae las letras de la palabra y, mezcladas
/// con ellas, las que más se confunden con cada una. Así escribir sigue
/// siendo un ejercicio (hay que elegir entre «b» y «d», entre «s» y «c») sin
/// abrir el teclado del sistema, que sugiere y corrige la palabra.
class DictationKeyboard {
  const DictationKeyboard._();

  /// Mínimo de teclas: con menos, la palabra casi se arma sola.
  static const int minKeys = 8;

  /// Máximo de teclas que caben grandes en dos filas de un celular.
  static const int maxKeys = 12;

  /// Letras que se suelen confundir con cada una al escribir en español, de
  /// la más a la menos frecuente: por forma (b/d/p/q, m/n, n/u), por sonido
  /// (b/v, c/s/z, g/j, r/l) o por vocal vecina. Es un criterio de diseño del
  /// juego, no una tabla clínica.
  static const Map<String, List<String>> confusables = {
    'a': ['e', 'o'],
    'b': ['d', 'p', 'v', 'q'],
    'c': ['s', 'z', 'k', 'q'],
    'd': ['b', 'p', 'q', 't'],
    'e': ['a', 'i'],
    'f': ['t', 'j'],
    'g': ['j', 'q', 'p'],
    'h': ['n', 'b'],
    'i': ['e', 'l', 'j'],
    'j': ['g', 'i'],
    'k': ['c', 'q'],
    'l': ['i', 't', 'r'],
    'm': ['n', 'w'],
    'n': ['m', 'u', 'ñ'],
    'ñ': ['n', 'm'],
    'o': ['a', 'u'],
    'p': ['q', 'b', 'd'],
    'q': ['p', 'g', 'c'],
    'r': ['l', 'n'],
    's': ['c', 'z'],
    't': ['d', 'f', 'l'],
    'u': ['n', 'o', 'v'],
    'v': ['b', 'u'],
    'w': ['m', 'v'],
    'x': ['s', 'k'],
    'y': ['i', 'l'],
    'z': ['s', 'c'],
  };

  /// Teclas para escribir [word], en orden aleatorio.
  ///
  /// Siempre están todas las letras de la palabra (una tecla por letra,
  /// aunque se repita: cada tecla se puede tocar varias veces). El resto,
  /// hasta completar entre [minKeys] y [maxKeys], son letras confundibles.
  static List<String> keysFor(String word, {Random? random}) {
    final letters = <String>[];
    for (final rune in word.toLowerCase().runes) {
      final letter = String.fromCharCode(rune);
      if (!letters.contains(letter)) letters.add(letter);
    }
    final target = max(
      letters.length,
      min(maxKeys, max(minKeys, letters.length + 3)),
    );

    final keys = [...letters];
    // Primero la más confundible de cada letra, luego la segunda, etc.
    for (var rank = 0; keys.length < target && rank < 4; rank++) {
      for (final letter in letters) {
        if (keys.length >= target) break;
        final options = confusables[letter] ?? const <String>[];
        if (rank < options.length && !keys.contains(options[rank])) {
          keys.add(options[rank]);
        }
      }
    }
    return keys..shuffle(random ?? Random());
  }
}
