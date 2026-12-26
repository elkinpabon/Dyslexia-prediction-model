import 'dart:io';

import 'package:dyslexia_app/core/theme/app_theme.dart';
import 'package:dyslexia_app/data/models/activity_result.dart';
import 'package:dyslexia_app/data/models/child_profile.dart';
import 'package:dyslexia_app/data/models/round_data.dart';
import 'package:dyslexia_app/data/services/report/screening_report_service.dart';
import 'package:dyslexia_app/features/activities/shared/activity_progress_scope.dart';
import 'package:dyslexia_app/features/activities/shared/round_order.dart';
import 'package:dyslexia_app/features/results/widgets/prediction_card.dart';
import 'package:dyslexia_app/features/screening/screens/screening_test_screen.dart';
import 'package:dyslexia_app/features/screening/widgets/letter_cell.dart';
import 'package:dyslexia_app/features/screening/widgets/visual_phase_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

ActivityResult _result(String result, String level, double probability) =>
    ActivityResult(
      activityId: 'screening_test',
      activityName: 'Prueba de cribado',
      timestamp: DateTime(2026, 12, 24),
      result: result,
      probability: probability,
      confidence: 60,
      details: {'risk_level': level, 'recommendation': 'Recomendación.'},
      duration: const Duration(minutes: 8),
    );

void main() {
  testWidgets('acertar y fallar se ven exactamente igual', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    // Una tarea visual ya hecha: la sesión continúa en la fase visual.
    Future<List<String>> framesAfterAnswer({required bool correct}) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: ActivityProgressScope(
            key: UniqueKey(),
            attemptId: 'intento',
            rounds: [
              RoundData.calculate(
                roundNumber: 1,
                clicks: 1,
                hits: 1,
                misses: 0,
              ),
            ],
            elapsedSeconds: 0,
            onProgress: (_, __) {},
            onFinish: (_) {},
            child: const ScreeningTestScreen(userId: 'u', childId: 'n'),
          ),
        ),
      );
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.tap(find.text('Continuar'));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      final task = tester
          .widget<VisualPhaseView>(find.byType(VisualPhaseView))
          .controller
          .taskState;
      await tester.tap(
        find
            .widgetWithText(
              LetterCell,
              task[correct ? 'target' : 'distractor'] as String,
            )
            .first,
      );
      final frames = <String>[];
      for (var i = 0; i < 24; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        final overlay = find.ancestor(
          of: find.byIcon(Icons.touch_app_rounded),
          matching: find.byType(FadeTransition),
        );
        final views = find.ancestor(
          of: find.byType(VisualPhaseView),
          matching: find.byType(FadeTransition),
        );
        String opacities(Finder finder) => tester
            .widgetList<FadeTransition>(finder)
            .map((fade) => fade.opacity.value.toStringAsFixed(3))
            .join(',');
        frames.add(
          '${opacities(overlay)} | ${opacities(views)} | '
          '${find.byType(CircularProgressIndicator).evaluate().length}',
        );
      }
      return frames;
    }

    final success = await framesAfterAnswer(correct: true);
    final failure = await framesAfterAnswer(correct: false);
    expect(failure, success);
    // La comparación solo vale si de verdad hubo animación.
    expect(success.toSet().length, greaterThan(5));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('la tarjeta da una sola conclusión por nivel', (tester) async {
    Future<void> show(ActivityResult result) => tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(child: PredictionCard(result: result)),
        ),
      ),
    );

    for (final (result, level) in [
      ('NO', 'Bajo'),
      ('NO', 'Medio'),
      ('SÍ', 'Medio'),
      ('SÍ', 'Alto'),
    ]) {
      await show(_result(result, level, 10.2));
      expect(find.text('RIESGO ${level.toUpperCase()}'), findsOneWidget);
      expect(find.text('10.2%'), findsOneWidget);
      expect(find.textContaining('SIN RIESGO'), findsNothing);
      expect(find.text(result), findsNothing);
    }

    await show(_result('NO', RiskLevel.inconclusive, 1.7));
    expect(find.text('RESULTADO NO CONCLUYENTE'), findsOneWidget);
    expect(find.textContaining('1.7'), findsNothing);
    expect(find.textContaining('RIESGO BAJO'), findsNothing);
    expect(find.byIcon(Icons.check_circle_rounded), findsNothing);
  });

  test('el informe PDF admite un resultado no concluyente', () async {
    final bytes = await ScreeningReportService().buildPdf(
      result: _result('NO', RiskLevel.inconclusive, 1.7),
      child: ChildProfile(
        id: 'n',
        tutorId: 't',
        name: 'Perfil',
        age: 8,
        gender: 'Female',
        createdAt: DateTime(2026),
      ),
    );
    expect(bytes, isNotEmpty);
  });

  test('el informe PDF no usa caracteres que su fuente no dibuja', () {
    final safe = ScreeningReportService.pdfSafe(
      'Niño — «riesgo» “alto”… año\u00A02026 – 测',
    );
    expect(safe, 'Niño - «riesgo» "alto"... año 2026 - ?');
    expect(safe.runes.every((rune) => rune <= 0xFF), isTrue);

    final source = File(
      'lib/data/services/report/screening_report_service.dart',
    ).readAsStringSync();
    final literals = RegExp(r"'[^'\n]*'").allMatches(source);
    for (final literal in literals) {
      expect(
        literal.group(0)!.runes.every((rune) => rune <= 0xFF),
        isTrue,
        reason: 'texto fuera de Latin-1: ${literal.group(0)}',
      );
    }
  });

  test('las rondas de práctica se mezclan y se conservan al reanudar', () {
    final order = shuffledRounds(10, attemptId: 'intento-1');
    expect(order, unorderedEquals(List.generate(10, (i) => i + 1)));
    expect(shuffledRounds(10, attemptId: 'intento-1'), order);
    expect(
      {
        for (var i = 0; i < 20; i++) shuffledRounds(10, attemptId: '$i').first,
      }.length,
      greaterThan(3),
    );
  });
}
