import 'dart:math';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dyslexia_app/data/models/round_data.dart';
import 'package:dyslexia_app/data/models/screening_progress.dart';
import 'package:dyslexia_app/data/services/audio/audio_service.dart';
import 'package:dyslexia_app/features/screening/controllers/screening_test_controller.dart';
import 'package:dyslexia_app/features/screening/models/screening_phase.dart';
import 'package:dyslexia_app/features/screening/models/screening_task_bank.dart';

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

  RoundData doneRound(int number, {int? task}) => RoundData.calculate(
    roundNumber: number,
    taskNumber: task,
    clicks: 1,
    hits: 1,
    misses: 0,
  );

  ScreeningTestController controllerWith({
    List<RoundData> done = const [],
    int seed = 7,
  }) => ScreeningTestController(
    userId: 'tutor-1',
    childId: 'nino-1',
    audioService: _SilentAudio(),
    random: Random(seed),
    resumeFrom: done.isEmpty
        ? null
        : ScreeningProgress(
            userId: 'tutor-1',
            childId: 'nino-1',
            nextTask: done.length,
            rounds: done,
            elapsedSeconds: 60,
            savedAt: DateTime.now(),
          ),
  )..onShowPhaseIntro = (_, __, ___) async {};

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
    // Pausa tras la respuesta + microtasks de inicialización.
    async.elapse(const Duration(milliseconds: 600));
  }

  group('Flujo completo del test de cribado', () {
    test('una carga de audio fallida no registra una respuesta', () {
      fakeAsync((async) {
        final audio = _SilentAudio()..playbackWorks = false;
        // Con una tarea auditiva hecha, la sesión sigue en esa fase.
        final controller = ScreeningTestController(
          userId: 'tutor-1',
          childId: 'nino-1',
          audioService: audio,
          resumeFrom: ScreeningProgress(
            userId: 'tutor-1',
            childId: 'nino-1',
            nextTask: 1,
            rounds: [doneRound(1, task: 6)],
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
        async.elapse(const Duration(milliseconds: 600));
        expect(controller.currentTask, 1);

        audio.playbackWorks = true;
        controller.playAuditorySound();
        async.flushMicrotasks();
        controller.handleAuditoryTap(letter);
        async.elapse(const Duration(milliseconds: 600));
        expect(controller.currentTask, 2);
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
        // Las tareas salen mezcladas, pero cada una exactamente una vez, y
        // el modelo las recibe en el orden del banco.
        final tasks = result!.rounds.map((r) => r.taskId).toList();
        final bankOrder = List.generate(32, (i) => i + 1);
        expect(tasks, isNot(bankOrder));
        expect(tasks, unorderedEquals(bankOrder));
        final ordered = result!.inTaskOrder().rounds;
        expect(ordered.map((r) => r.roundNumber), bankOrder);
        expect(ordered.first.toJson().containsKey('task_number'), isFalse);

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
        final controller = controllerWith(done: [doneRound(1)]);
        final progressLog = <ScreeningProgress>[];
        controller.onProgressChanged = progressLog.add;
        controller.start();
        async.elapse(const Duration(milliseconds: 100));

        // Tarea visual: fallar dos veces y acertar a la tercera.
        final target = controller.taskState['target'] as String;
        final distractor = controller.taskState['distractor'] as String;
        controller.handleVisualTap(distractor);
        async.elapse(const Duration(milliseconds: 600));
        controller.handleVisualTap(distractor);
        async.elapse(const Duration(milliseconds: 600));
        controller.handleVisualTap(target);
        async.elapse(const Duration(milliseconds: 600));

        expect(progressLog, hasLength(1));
        final round = progressLog.first.rounds.last;
        expect(round.clicks, 3);
        expect(round.hits, 1);
        expect(round.misses, 2);
        expect(round.clicks, round.hits + round.misses);

        controller.dispose();
      });
    });

    test('acertar al segundo intento termina la tarea', () {
      fakeAsync((async) {
        final controller = controllerWith(done: [doneRound(1)]);
        final progressLog = <ScreeningProgress>[];
        controller.onProgressChanged = progressLog.add;
        controller.start();
        async.flushMicrotasks();

        controller.handleVisualTap(controller.taskState['distractor']);
        async.elapse(const Duration(milliseconds: 600));
        expect(controller.currentTask, 1);
        controller.handleVisualTap(controller.taskState['target']);
        async.elapse(const Duration(milliseconds: 600));

        expect(controller.currentTask, 2);
        final last = progressLog.single.rounds.last;
        expect((last.clicks, last.hits, last.misses), (2, 1, 1));
        controller.dispose();
      });
    });

    test('la memoria también termina al acertar en el segundo intento', () {
      fakeAsync((async) {
        final controller = controllerWith(done: [doneRound(1, task: 11)]);
        controller.start();
        async.elapse(const Duration(seconds: 12));
        final sequence = List<String>.from(controller.taskState['sequence']);
        final wrong = ScreeningTaskBank.spanishAlphabet.firstWhere(
          (letter) => !sequence.contains(letter),
        );
        for (var i = 0; i < sequence.length; i++) {
          controller.handleMemoryInput(wrong);
        }
        async.elapse(const Duration(seconds: 12));
        expect(controller.currentTask, 1);
        expect(controller.taskState['sequence'], sequence);
        sequence.forEach(controller.handleMemoryInput);
        async.elapse(const Duration(milliseconds: 600));
        expect(controller.currentTask, 2);
        controller.dispose();
      });
    });

    test('tres fallos cierran la tarea sin acierto', () {
      fakeAsync((async) {
        final controller = controllerWith(done: [doneRound(1)]);
        final progressLog = <ScreeningProgress>[];
        controller.onProgressChanged = progressLog.add;
        controller.start();
        async.flushMicrotasks();
        for (var i = 0; i < 3; i++) {
          controller.handleVisualTap(controller.taskState['distractor']);
          async.elapse(const Duration(milliseconds: 600));
        }
        expect(controller.currentTask, 2);
        final last = progressLog.single.rounds.last;
        expect((last.clicks, last.hits, last.misses), (3, 0, 3));
        controller.dispose();
      });
    });

    test('la respuesta correcta no ocupa siempre la primera opción', () {
      fakeAsync((async) {
        for (final (task, key) in [
          (6, 'target'),
          (16, 'word'),
          (29, 'missingLetter'),
        ]) {
          final positions = <int>{};
          for (var seed = 0; seed < 40; seed++) {
            final controller = controllerWith(
              done: [doneRound(1, task: task)],
              seed: seed,
            )..start();
            async.flushMicrotasks();
            final state = controller.taskState;
            positions.add((state['options'] as List).indexOf(state[key]));
            controller.dispose();
          }
          expect(positions, {0, 1, 2, 3}, reason: key);
        }
      });
    });

    test('la reanudación completa solo las tareas que faltan', () {
      fakeAsync((async) {
        // Avance guardado por una versión anterior, sin número de tarea.
        final controller = controllerWith(
          done: [for (var i = 1; i <= 12; i++) doneRound(i)],
        );
        final intros = <bool>[];
        ActivityRoundResult? result;
        controller.onShowPhaseIntro = (_, __, isFirst) async {
          intros.add(isFirst);
        };
        controller.onFinished = (value) => result = value;
        controller.start();
        async.flushMicrotasks();

        // Primero acaba la memoria, que quedó a medias, sin repetir la intro.
        expect(controller.phase.phase, ScreeningPhase.memory);
        expect(intros, [false]);
        async.elapse(const Duration(seconds: 2));
        expect(controller.elapsedSeconds.value, greaterThanOrEqualTo(60));

        for (var i = 0; i < 20 && result == null; i++) {
          answerCurrentTask(async, controller);
        }
        expect(intros, [false, true, true, true, true]);
        expect(
          result!.rounds.map((r) => r.taskId),
          unorderedEquals(List.generate(32, (i) => i + 1)),
        );
        controller.dispose();
      });
    });
  });
}
