import 'dart:math';

import 'package:dyslexia_app/core/theme/app_theme.dart';
import 'package:dyslexia_app/data/models/round_data.dart';
import 'package:dyslexia_app/data/models/screening_progress.dart';
import 'package:dyslexia_app/data/services/audio/audio_service.dart';
import 'package:dyslexia_app/features/screening/controllers/screening_test_controller.dart';
import 'package:dyslexia_app/features/screening/models/screening_phase.dart';
import 'package:dyslexia_app/features/screening/widgets/instruction_panel.dart';
import 'package:dyslexia_app/features/screening/widgets/letter_cell.dart';
import 'package:dyslexia_app/features/screening/widgets/screening_stage.dart';
import 'package:dyslexia_app/shared/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _SilentAudio implements AudioService {
  @override
  Future<void> initializeTts() async {}
  @override
  Future<void> prepare(String text, {double? rate}) async {}
  @override
  Future<bool> speak(
    String text, {
    double? rate,
    double? pitch,
    Object? owner,
  }) async => true;
  @override
  Future<void> speakWithPause(
    String text, {
    double? rate,
    double? pitch,
    Duration pause = const Duration(milliseconds: 800),
    Object? owner,
  }) async {}
  @override
  Future<void> stopSpeaking({Object? owner}) async {}
  @override
  void dispose() {}
}

/// Lado mínimo, en dp, que debe conservar cada opción para poder tocarla.
const _minTouch = 44.0;

/// El niño debe ver la consigna y TODAS las opciones de cada una de las 32
/// tareas sin deslizar, también en un celular (la app solo funciona en
/// horizontal, así que el alto disponible es muy poco).
void main() {
  const screens = {
    'celular pequeño (640×360)': Size(640, 360),
    'celular (891×411)': Size(891, 411),
    'tablet (1280×800)': Size(1280, 800),
  };

  /// Controlador detenido en la tarea [taskId]: las otras 31 ya están hechas.
  ScreeningTestController controllerAt(int taskId) {
    final done = [
      for (var task = 0; task < ScreeningTestController.totalTasks; task++)
        if (task != taskId) task,
    ];
    return ScreeningTestController(
      userId: 'tutor',
      childId: 'perfil',
      audioService: _SilentAudio(),
      random: Random(taskId),
      resumeFrom: ScreeningProgress(
        userId: 'tutor',
        childId: 'perfil',
        nextTask: done.length,
        rounds: [
          for (final (index, task) in done.indexed)
            RoundData.calculate(
              roundNumber: index + 1,
              taskNumber: task + 1,
              clicks: 1,
              hits: 1,
              misses: 0,
            ),
        ],
        elapsedSeconds: 0,
        savedAt: DateTime(2026),
      ),
    )..onShowPhaseIntro = (_, __, ___) async {};
  }

  for (final MapEntry(key: name, value: size) in screens.entries) {
    testWidgets('las 32 tareas caben completas en $name', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      final screen = Offset.zero & size;
      final problems = <String>[];

      for (var taskId = 0; taskId < 32; taskId++) {
        final controller = controllerAt(taskId);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: SafeArea(
                child: ScreeningStage(
                  key: ValueKey(taskId),
                  controller: controller,
                  onBack: () {},
                ),
              ),
            ),
          ),
        );
        controller.start();
        expect(controller.currentTaskId, taskId);
        // La fase de memoria muestra primero la secuencia (hasta 12 s).
        for (var i = 0; i < 140; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          if (controller.phase.phase != ScreeningPhase.memory && i > 8) break;
          if (controller.taskState['phase'] == 'reproducing' && i > 8) {
            await tester.pump(const Duration(milliseconds: 600));
            break;
          }
        }

        final label = 'tarea ${taskId + 1} (${controller.phase.label})';
        final answers = <Finder>[
          find.byType(LetterCell),
          find.byType(OptionTile),
          for (final answer in ['SIN ERROR', 'CON ERROR'])
            find.ancestor(
              of: find.text(answer),
              matching: find.byType(TapScale),
            ),
        ];
        final rects = [
          for (final finder in answers)
            for (final element in finder.evaluate())
              tester.getRect(find.byElementPredicate((e) => e == element)),
        ];
        final expected = switch (controller.phase.phase) {
          ScreeningPhase.memory => 27,
          ScreeningPhase.speed => 2,
          ScreeningPhase.visual =>
            (controller.taskState['letters'] as List).length,
          ScreeningPhase.wrongLetter =>
            (controller.taskState['word'] as String).length,
          _ => (controller.taskState['options'] as List).length,
        };
        if (rects.length != expected) {
          problems.add('$label: ${rects.length} opciones de $expected');
        }
        for (final rect in rects) {
          if (rect.intersect(screen) != rect) {
            problems.add('$label: opción fuera de la pantalla en $rect');
            break;
          }
        }
        final smallest = rects.fold<double>(
          double.infinity,
          (value, rect) => min(value, rect.shortestSide),
        );
        if (smallest < _minTouch) {
          problems.add('$label: opciones de ${smallest.toStringAsFixed(1)} dp');
        }
        // La consigna y la ayuda también quedan a la vista.
        for (final finder in [
          if (controller.phase.phase != ScreeningPhase.memory)
            find.byType(InstructionPanel),
          find.byType(PhaseHelpButton),
        ]) {
          if (finder.evaluate().length != 1 ||
              tester.getRect(finder).intersect(screen) !=
                  tester.getRect(finder)) {
            problems.add('$label: consigna o ayuda fuera de la pantalla');
          }
        }
        expect(tester.takeException(), isNull, reason: label);

        await tester.pumpWidget(const SizedBox());
        controller.dispose();
        await tester.pump(const Duration(seconds: 2));
      }

      expect(problems, isEmpty, reason: problems.join('\n'));
    });
  }
}
