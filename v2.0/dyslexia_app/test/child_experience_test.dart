import 'dart:math';

import 'package:dyslexia_app/core/theme/app_theme.dart';
import 'package:dyslexia_app/features/activities/dictation/logic/dictation_evaluator.dart';
import 'package:dyslexia_app/features/activities/dictation/logic/dictation_keyboard.dart';
import 'package:dyslexia_app/features/activities/dictation/widgets/dictation_answer_field.dart';
import 'package:dyslexia_app/features/activities/dictation/widgets/dictation_letter_keyboard.dart';
import 'package:dyslexia_app/features/results/widgets/celebration_header.dart';
import 'package:dyslexia_app/shared/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget child) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(body: Center(child: child)),
);

void main() {
  group('Mosaico de letras del Dictado', () {
    test('toda palabra se puede escribir con sus teclas', () {
      for (final word in DictationEvaluator.words) {
        final keys = DictationKeyboard.keysFor(word, random: Random(1));
        for (final letter in word.split('')) {
          expect(keys, contains(letter), reason: '«$word» necesita «$letter»');
        }
        expect(keys.toSet().length, keys.length, reason: 'teclas repetidas');
      }
    });

    test('no es el abecedario: letras de la palabra y sus parecidas', () {
      for (final word in DictationEvaluator.words) {
        final keys = DictationKeyboard.keysFor(word, random: Random(1));
        final letters = word.split('').toSet();
        final extra = keys.where((key) => !letters.contains(key)).toList();

        expect(
          keys.length,
          inInclusiveRange(
            DictationKeyboard.minKeys,
            DictationKeyboard.maxKeys,
          ),
          reason: word,
        );
        expect(extra.length, greaterThanOrEqualTo(3), reason: word);
        // Cada tecla de más se confunde con alguna letra de la palabra.
        final confusable = {
          for (final letter in letters)
            ...?DictationKeyboard.confusables[letter],
        };
        for (final key in extra) {
          expect(confusable, contains(key), reason: '«$key» en «$word»');
        }
        // Solo minúsculas: «b», «d», «p» y «q» solo se confunden así.
        for (final key in keys) {
          expect(key, key.toLowerCase());
        }
      }
    });

    test('las confusiones típicas están entre las opciones', () {
      List<String> keys(String word) => DictationKeyboard.keysFor(word);
      expect(keys('libro'), containsAll(['b', 'd']));
      expect(keys('perro'), containsAll(['p', 'q']));
      expect(keys('mesa'), containsAll(['m', 'n', 's', 'c']));
      expect(keys('ventana'), containsAll(['v', 'b']));
    });

    test('las teclas salen en distinto orden', () {
      final orders = {
        for (var seed = 0; seed < 8; seed++)
          DictationKeyboard.keysFor('mariposa', random: Random(seed)).join(),
      };
      expect(orders.length, greaterThan(1));
    });

    testWidgets('tocar una letra la entrega y no abre el teclado', (
      tester,
    ) async {
      final typed = <String>[];
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 420,
            height: 200,
            child: DictationLetterKeyboard(
              letters: const ['c', 'a', 's', 'z', 'e', 'o', 'k', 'q'],
              enabled: true,
              onLetter: typed.add,
            ),
          ),
        ),
      );

      for (final letter in ['c', 'a', 's', 'a']) {
        await tester.tap(find.text(letter));
        await tester.pump();
      }
      expect(typed.join(), 'casa');
      expect(find.byType(EditableText), findsNothing);
      expect(tester.testTextInput.hasAnyClients, isFalse);
      // Todas las teclas caben y miden al menos 48 dp.
      for (final tile in find.byType(OptionTile).evaluate()) {
        expect(tile.size!.shortestSide, greaterThanOrEqualTo(48));
      }
    });

    testWidgets('la casilla muestra la pista y luego lo escrito', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const DictationAnswerField(text: '', enabled: true)),
      );
      expect(find.text(DictationAnswerField.hint), findsOneWidget);

      await tester.pumpWidget(
        _app(const DictationAnswerField(text: 'bicicleta', enabled: true)),
      );
      expect(find.text('bicicleta'), findsOneWidget);
      expect(find.text(DictationAnswerField.hint), findsNothing);
    });
  });

  group('Vocabulario', () {
    testWidgets('los juegos cuentan rondas y el cribado tareas', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RoundProgressHud(
                currentRound: 3,
                totalRounds: 10,
                accent: Colors.blue,
              ),
              RoundProgressHud(
                currentRound: 11,
                totalRounds: 32,
                accent: Colors.red,
                unit: 'Tarea',
              ),
            ],
          ),
        ),
      );

      expect(find.text('Ronda 3/10'), findsOneWidget);
      expect(find.text('Tarea 11/32'), findsOneWidget);
    });

    testWidgets('el resultado usa la misma palabra que la actividad', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const CelebrationHeader(
            activityName: 'Dictado Auditivo',
            roundsCompleted: 10,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('10 rondas completadas'), findsOneWidget);

      await tester.pumpWidget(
        _app(
          const CelebrationHeader(
            activityName: 'Prueba de cribado',
            roundsCompleted: 32,
            celebrate: false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('32 tareas completadas'), findsOneWidget);
      expect(find.text('¡Lo lograste!'), findsNothing);
    });
  });
}
