import 'package:dyslexia_app/core/theme/app_theme.dart';
import 'package:dyslexia_app/features/activities/dictation/widgets/dictation_answer_field.dart';
import 'package:dyslexia_app/features/results/widgets/celebration_header.dart';
import 'package:dyslexia_app/shared/widgets/game/round_progress_hud.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget child) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(body: Center(child: child)),
);

void main() {
  group('Dictado', () {
    testWidgets('el teclado no sugiere ni corrige la palabra dictada', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          DictationAnswerField(
            controller: TextEditingController(),
            enabled: true,
          ),
        ),
      );

      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.autocorrect, isFalse);
      expect(field.enableSuggestions, isFalse);
      expect(field.enableIMEPersonalizedLearning, isFalse);
      expect(field.textCapitalization, TextCapitalization.none);
      expect(
        field.spellCheckConfiguration,
        const SpellCheckConfiguration.disabled(),
      );
      expect(field.keyboardType, TextInputType.text);
    });

    testWidgets('con el teclado abierto en celular el campo cabe en 80 dp', (
      tester,
    ) async {
      Future<double> heightOf({required bool dense}) async {
        await tester.pumpWidget(
          _app(
            DictationAnswerField(
              key: ValueKey(dense),
              controller: TextEditingController(text: 'bicicleta'),
              enabled: true,
              dense: dense,
            ),
          ),
        );
        await tester.pumpAndSettle();
        return tester.getSize(find.byType(DictationAnswerField)).height;
      }

      final normal = await heightOf(dense: false);
      final dense = await heightOf(dense: true);
      expect(dense, lessThan(normal));
      expect(dense, lessThanOrEqualTo(80));
      expect(find.text('bicicleta'), findsOneWidget);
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
