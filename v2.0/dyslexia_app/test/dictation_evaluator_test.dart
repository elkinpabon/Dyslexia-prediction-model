import 'package:dyslexia_app/features/activities/dictation/logic/dictation_evaluator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Distancia de edición del dictado', () {
    test('cuenta una operación por sustitución, omisión o letra de sobra', () {
      expect(DictationEvaluator.levenshteinDistance('casa', 'casa'), 0);
      expect(DictationEvaluator.levenshteinDistance('caza', 'casa'), 1);
      expect(DictationEvaluator.levenshteinDistance('mes', 'mesa'), 1);
      expect(DictationEvaluator.levenshteinDistance('sool', 'sol'), 1);
      expect(DictationEvaluator.levenshteinDistance('', 'sol'), 3);
      expect(DictationEvaluator.levenshteinDistance('sol', ''), 3);
    });

    test('una transposición de letras vecinas cuesta dos operaciones', () {
      expect(DictationEvaluator.levenshteinDistance('lirbo', 'libro'), 2);
    });

    test('no depende del orden de los argumentos', () {
      const pairs = [
        ('visicleta', 'bicicleta'),
        ('pero', 'perro'),
        ('ezcuela', 'escuela'),
        ('conputadora', 'computadora'),
      ];
      for (final (written, target) in pairs) {
        expect(
          DictationEvaluator.levenshteinDistance(written, target),
          DictationEvaluator.levenshteinDistance(target, written),
        );
      }
    });

    test('las confusiones b/v y c/s se cuentan como sustituciones', () {
      expect(DictationEvaluator.levenshteinDistance('visicleta', 'bicicleta'), 2);
      expect(DictationEvaluator.levenshteinDistance('ezcuela', 'escuela'), 1);
    });
  });

  group('Puntuación de la ronda de dictado', () {
    test('aciertos y fallos suman la longitud de la cadena más larga', () {
      final short = DictationEvaluator.evaluate(
        userInput: 'pero',
        targetWord: 'perro',
      );
      expect((short.hits, short.misses), (4, 1));

      final long = DictationEvaluator.evaluate(
        userInput: 'solxx',
        targetWord: 'sol',
      );
      expect((long.hits, long.misses), (3, 2));
    });

    test('la similitud es 1 solo cuando la palabra está bien escrita', () {
      for (final word in DictationEvaluator.words) {
        expect(
          DictationEvaluator.accuracyFor(userInput: word, targetWord: word),
          1.0,
        );
      }
      expect(
        DictationEvaluator.accuracyFor(userInput: '', targetWord: 'sol'),
        0.0,
      );
    });

    test('las letras de sobra restan, no pasan como acierto completo', () {
      final accuracy = DictationEvaluator.accuracyFor(
        userInput: 'solxx',
        targetWord: 'sol',
      );
      expect(accuracy, closeTo(0.6, 1e-9));
      expect(accuracy, lessThan(DictationEvaluator.successThreshold));
    });

    test('un error en una palabra larga supera el umbral; en una corta, no', () {
      double accuracy(String written, String target) =>
          DictationEvaluator.accuracyFor(userInput: written, targetWord: target);

      expect(accuracy('ezcuela', 'escuela'), closeTo(6 / 7, 1e-9));
      expect(accuracy('visicleta', 'bicicleta'), closeTo(7 / 9, 1e-9));
      expect(
        accuracy('visicleta', 'bicicleta'),
        greaterThanOrEqualTo(DictationEvaluator.successThreshold),
      );
      expect(accuracy('sal', 'sol'), closeTo(2 / 3, 1e-9));
      expect(
        accuracy('sal', 'sol'),
        lessThan(DictationEvaluator.successThreshold),
      );
    });
  });
}
