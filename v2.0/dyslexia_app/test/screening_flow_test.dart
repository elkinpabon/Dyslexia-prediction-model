import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dyslexia_app/data/models/round_data.dart';
import 'package:dyslexia_app/data/models/screening_progress.dart';
import 'package:dyslexia_app/data/services/audio/audio_service.dart';
import 'package:dyslexia_app/features/screening/controllers/screening_test_controller.dart';
import 'package:dyslexia_app/features/screening/models/screening_phase.dart';

/// TTS silencioso: en los tests no hay plataforma, y los futures del
/// plugin real se completarían fuera de la zona de fakeAsync.
class _SilentAudio implements AudioService {
  bool playbackWorks = true;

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
  }) async => playbackWorks;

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

/// Test de flujo COMPLETO del instrumento de medición: recorre las 32
/// tareas del cribado respondiendo correctamente, y verifica el contrato
/// que consume el modelo ML (32 rondas, invariante de métricas) y la
/// maquinaria de reanudación (progreso emitido tras cada tarea).
///
/// Se usa fakeAsync para controlar los timers del test (delays de avance,
/// secuencias de memoria) sin esperar tiempo real. El TTS se degrada solo
/// en el entorno de test (los canales de plataforma devuelven null).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Responde correctamente la tarea actual según su fase.
  void answerCurrentTask(FakeAsync async, ScreeningTestController controller) {
    final state = controller.taskState;
    switch (controller.phase.phase) {
      case ScreeningPhase.visual:
        controller.handleVisualTap(state['target'] as String);
      case ScreeningPhase.auditory:
        controller.playAuditorySound();
        async.flushMicrotasks();
        controller.handleAuditoryTap(state['target'] as String);
      case ScreeningPhase.memory:
        // Esperar a que termine la presentación de la secuencia.
        var guard = 0;
        while (state['phase'] != 'reproducing' && guard < 300) {
          async.elapse(const Duration(milliseconds: 200));
          guard++;
        }
        expect(
          state['phase'],
          'reproducing',
          reason: 'La secuencia de memoria nunca llegó a reproducirse',
        );
        final sequence = List<String>.from(state['sequence'] as List);
        for (final letter in sequence) {
          controller.handleMemoryInput(letter);
          async.elapse(const Duration(milliseconds: 50));
        }
      case ScreeningPhase.dictation:
        controller.playDictationWord();
        async.flushMicrotasks();
        controller.handleDictationTap(state['word'] as String);
      case ScreeningPhase.speed:
        // Correcto = decir "está bien" solo cuando NO hay error.
        controller.handleSpeedAnswer(!(state['hasError'] as bool));
      case ScreeningPhase.wrongLetter:
        controller.handleWrongLetterTap(state['wrongIndex'] as int);
      case ScreeningPhase.completeWord:
        controller.handleCompleteWordTap(state['missingLetter'] as String);
    }
    // Delay de avance (100 ms) + microtasks de inicialización.
    async.elapse(const Duration(milliseconds: 400));
  }

  group('Flujo completo del test de cribado', () {
    test('una carga de audio fallida no registra una respuesta', () {
      fakeAsync((async) {
        final audio = _SilentAudio()..playbackWorks = false;
        final taskIndex = ScreeningPhases.of(ScreeningPhase.auditory).firstTask;
        final controller = ScreeningTestController(
          userId: 'tutor-1',
          childId: 'nino-1',
          audioService: audio,
          resumeFrom: ScreeningProgress(
            userId: 'tutor-1',
            childId: 'nino-1',
            nextTask: taskIndex,
            rounds: List.generate(
              taskIndex,
              (index) => RoundData.calculate(
                roundNumber: index + 1,
                clicks: 1,
                hits: 1,
                misses: 0,
              ),
            ),
            elapsedSeconds: 60,
            savedAt: DateTime.now(),
          ),
        )..onShowPhaseIntro = (_, __, ___) async {};
        controller.start();
        async.flushMicrotasks();
        final letter = controller.taskState['target'] as String;
        controller.playAuditorySound();
        async.flushMicrotasks();
        controller.handleAuditoryTap(letter);
        async.elapse(const Duration(milliseconds: 400));
        expect(controller.currentTask, taskIndex);

        audio.playbackWorks = true;
        controller.playAuditorySound();
        async.flushMicrotasks();
        controller.handleAuditoryTap(letter);
        async.elapse(const Duration(milliseconds: 400));
        expect(controller.currentTask, taskIndex + 1);
        controller.dispose();
      });
    });

    test('recorre las 32 tareas y produce el contrato del modelo', () {
      fakeAsync((async) {
        final controller = ScreeningTestController(
          userId: 'tutor-1',
          childId: 'nino-1',
          audioService: _SilentAudio(),
        );

        ActivityRoundResult? result;
        final progressLog = <ScreeningProgress>[];
        controller.onShowPhaseIntro = (_, __, ___) async {};
        controller.onFinished = (r) => result = r;
        controller.onProgressChanged = progressLog.add;
        controller.start();
        async.elapse(const Duration(milliseconds: 100));

        var guard = 0;
        while (result == null && guard < ScreeningTestController.totalTasks) {
          answerCurrentTask(async, controller);
          guard++;
        }

        // --- Contrato que consume el backend/modelo ---
        expect(
          result,
          isNotNull,
          reason: 'El test no terminó tras responder todas las tareas',
        );
        expect(result!.rounds.length, ScreeningTestController.totalTasks);
        expect(result!.activityId, 'screening_test');

        for (final round in result!.rounds) {
          expect(
            round.clicks,
            round.hits + round.misses,
            reason:
                'Invariante de métricas roto en la ronda '
                '${round.roundNumber}',
          );
          // Todas las respuestas fueron correctas.
          expect(round.misses, 0);
          expect(round.accuracy, closeTo(1.0, 1e-9));
        }
        // Los números de ronda son 1..32 sin huecos.
        expect(
          result!.rounds.map((r) => r.roundNumber).toList(),
          List.generate(32, (i) => i + 1),
        );

        // --- Maquinaria de reanudación ---
        expect(
          progressLog.length,
          ScreeningTestController.totalTasks,
          reason: 'Debe emitirse progreso tras CADA tarea',
        );
        expect(progressLog.last.nextTask, ScreeningTestController.totalTasks);
        expect(progressLog.first.nextTask, 1);
        expect(progressLog[10].rounds.length, 11);

        controller.dispose();
      });
    });

    test('un fallo con reintento acumula misses sin romper el invariante', () {
      fakeAsync((async) {
        final controller = ScreeningTestController(
          userId: 'tutor-1',
          childId: 'nino-1',
          audioService: _SilentAudio(),
        );
        final progressLog = <ScreeningProgress>[];
        controller.onShowPhaseIntro = (_, __, ___) async {};
        controller.onProgressChanged = progressLog.add;
        controller.start();
        async.elapse(const Duration(milliseconds: 100));

        // Primera tarea (visual): fallar dos veces y acertar a la tercera.
        final target = controller.taskState['target'] as String;
        final distractor = controller.taskState['distractor'] as String;
        controller.handleVisualTap(distractor);
        async.elapse(const Duration(milliseconds: 400));
        controller.handleVisualTap(distractor);
        async.elapse(const Duration(milliseconds: 400));
        controller.handleVisualTap(target);
        async.elapse(const Duration(milliseconds: 400));

        expect(progressLog, hasLength(1));
        final round = progressLog.first.rounds.single;
        expect(round.clicks, 3);
        expect(round.hits, 1);
        expect(round.misses, 2);
        expect(round.clicks, round.hits + round.misses);

        controller.dispose();
      });
    });

    test('la reanudación continúa desde la tarea y el tiempo guardados', () {
      fakeAsync((async) {
        final saved = ScreeningProgress(
          userId: 'tutor-1',
          childId: 'nino-1',
          nextTask: 10,
          rounds: List.generate(
            10,
            (i) => RoundData.calculate(
              roundNumber: i + 1,
              clicks: 1,
              hits: 1,
              misses: 0,
            ),
          ),
          elapsedSeconds: 300,
          savedAt: DateTime.now(),
        );

        final controller = ScreeningTestController(
          userId: 'tutor-1',
          childId: 'nino-1',
          resumeFrom: saved,
          audioService: _SilentAudio(),
        );
        controller.onShowPhaseIntro = (_, __, ___) async {};
        controller.start();
        async.elapse(const Duration(milliseconds: 100));

        expect(controller.currentTask, 10);
        // Tarea 10 (0-based) pertenece a la fase de memoria (10-14).
        expect(controller.phase.phase, ScreeningPhase.memory);
        // El cronómetro continúa desde los 300 s acumulados.
        async.elapse(const Duration(seconds: 2));
        expect(controller.elapsedSeconds.value, greaterThanOrEqualTo(300));

        controller.dispose();
      });
    });
  });
}
