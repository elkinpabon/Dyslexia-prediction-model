import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/round_data.dart';
import '../../data/services/db/practice_progress_service.dart';
import '../../shared/widgets/widgets.dart';
import '../activities/dictation/text_rounds_screen.dart';
import '../activities/memory/memory_rounds_screen.dart';
import '../activities/shared/activity_progress_scope.dart';
import '../activities/sound_letter/sequence_rounds_screen.dart';
import '../activities/spelling/speed_rounds_screen.dart';
import '../activities/visual_discrimination/visual_discrimination_screen.dart';
import '../results/screens/round_results_screen.dart';

enum PracticeGame {
  visual(
    'visual_discrimination',
    'Discriminación Visual',
    'Busca las letras iguales al modelo',
    Icons.visibility_rounded,
    AppColors.activityVisual,
  ),
  sound(
    'sound_letter_correspondence',
    'Sonido-Letra',
    'Escucha el sonido y elige su letra',
    Icons.hearing_rounded,
    AppColors.activitySoundLetter,
  ),
  memory(
    'sequential_memory',
    'Memoria Secuencial',
    'Recuerda las letras en su orden',
    Icons.memory_rounded,
    AppColors.activityMemory,
  ),
  dictation(
    'audio_dictation',
    'Dictado Auditivo',
    'Escucha la palabra y escríbela con letras',
    Icons.keyboard_rounded,
    AppColors.activityDictation,
  ),
  spelling(
    'spelling_error_detection',
    'Errores Ortográficos',
    'Encuentra las palabras mal escritas',
    Icons.spellcheck_rounded,
    AppColors.activitySpelling,
  );

  final String id;
  final String title;
  final String description;
  final IconData icon;
  final Color color;
  static const totalRounds = 10;

  const PracticeGame(
    this.id,
    this.title,
    this.description,
    this.icon,
    this.color,
  );

  static PracticeGame? fromProgress(PracticeProgress progress) =>
      progress.rounds.length <= totalRounds
      ? values.where((game) => game.id == progress.activityId).firstOrNull
      : null;

  Widget _screen(String userId, String childId) => switch (this) {
    visual => VisualDiscriminationActivityScreen(
      userId: userId,
      childId: childId,
    ),
    sound => SequenceRoundsActivityScreen(userId: userId, childId: childId),
    memory => MemoryRoundsActivityScreen(userId: userId, childId: childId),
    dictation => TextRoundsActivityScreen(userId: userId, childId: childId),
    spelling => SpeedRoundsActivityScreen(userId: userId, childId: childId),
  };

  Future<void> play(BuildContext context, String userId, String childId) async {
    const progressService = PracticeProgressService();
    final saved = (await progressService.listFor(
      userId,
      childId,
    )).where((progress) => fromProgress(progress) == this).firstOrNull;
    if (!context.mounted) return;
    final attemptId =
        saved?.attemptId ??
        '${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 30)}';
    final rounds = saved?.rounds ?? const <RoundData>[];
    final elapsed = saved?.elapsedSeconds ?? 0;
    Future<void> pendingSave = Future.value();
    var saveFailed = false;
    var started = false;

    void save(List<RoundData> completed, int seconds) {
      started = true;
      final progress = PracticeProgress(
        attemptId: attemptId,
        activityId: id,
        rounds: completed,
        elapsedSeconds: seconds,
        savedAt: DateTime.now(),
      );
      pendingSave = pendingSave.then((_) async {
        try {
          await progressService.save(userId, childId, progress);
          saveFailed = false;
        } catch (_) {
          saveFailed = true;
        }
      });
    }

    final result = rounds.length == totalRounds
        ? ActivityRoundResult(
            activityId: id,
            activityName: title,
            rounds: rounds,
            startTime: rounds.last.timestamp.subtract(
              Duration(seconds: elapsed),
            ),
            endTime: rounds.last.timestamp,
            totalDuration: Duration(seconds: elapsed),
          )
        : await Navigator.of(context).push<ActivityRoundResult>(
            AppPageRoute<ActivityRoundResult>(
              builder: (routeContext) => ActivityProgressScope(
                attemptId: attemptId,
                rounds: rounds,
                elapsedSeconds: elapsed,
                isResuming: saved != null,
                onStart: () => save(rounds, elapsed),
                onProgress: save,
                onFinish: (result) {
                  if (ModalRoute.of(routeContext)?.isCurrent == true) {
                    Navigator.of(routeContext).pop(result);
                  }
                },
                child: _screen(userId, childId),
              ),
            ),
          );
    await pendingSave;
    if (!context.mounted) return;
    if (result != null) {
      await context.pushScreen(
        RoundResultsScreen(
          result: result,
          userId: userId,
          childId: childId,
          practiceAttemptId: attemptId,
        ),
      );
    } else if (saveFailed) {
      AppSnackbar.warning(
        context,
        'No se pudo guardar el avance más reciente.',
      );
    } else if (started) {
      AppSnackbar.success(context, 'Avance guardado en Actividades recientes.');
    }
  }
}
