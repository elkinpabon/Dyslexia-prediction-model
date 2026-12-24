import 'package:flutter/material.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/round_data.dart';
import '../../../data/services/db/screening_progress_service.dart';
import '../../../shared/widgets/widgets.dart';
import '../../results/screens/round_results_screen.dart';
import '../../activities/shared/activity_progress_scope.dart';
import '../../../data/models/screening_progress.dart';
import '../controllers/screening_flow_controller.dart';
import '../controllers/screening_test_controller.dart';
import '../models/screening_phase.dart';
import '../widgets/complete_word_phase_view.dart';
import '../widgets/dictation_phase_view.dart';
import '../widgets/memory_phase_view.dart';
import '../widgets/screening_hud.dart';
import '../widgets/screening_modals.dart';
import '../widgets/sound_letter_phase_view.dart';
import '../widgets/speed_phase_view.dart';
import '../widgets/visual_phase_view.dart';
import '../widgets/wrong_letter_phase_view.dart';

/// Test de cribado: pantalla delgada de composición.
///
/// Toda la lógica vive en [ScreeningTestController]; aquí solo se compone
/// el HUD, la vista de la fase actual (una por tipo de tarea) y el wiring
/// de modales/navegación.
class ScreeningTestScreen extends StatefulWidget {
  final String userId;
  final String childId;
  final bool resumeSaved;

  const ScreeningTestScreen({
    super.key,
    required this.userId,
    required this.childId,
    this.resumeSaved = false,
  });

  @override
  State<ScreeningTestScreen> createState() => _ScreeningTestScreenState();
}

class _ScreeningTestScreenState extends State<ScreeningTestScreen> {
  final _progressService = ScreeningProgressService();
  ScreeningTestController? _controller;
  bool _showingExitDialog = false;

  @override
  void initState() {
    super.initState();
    // La inicialización es asíncrona: primero se comprueba si hay un
    // test interrumpido reanudable para este niño.
    WidgetsBinding.instance.addPostFrameCallback((_) => _initTest());
  }

  Future<void> _initTest() async {
    if (!mounted) return;
    final assigned = ActivityProgressScope.of(context);
    if (assigned != null) {
      _startController(
        ScreeningProgress(
          userId: widget.userId,
          childId: widget.childId,
          nextTask: assigned.rounds.length,
          rounds: assigned.rounds,
          elapsedSeconds: assigned.elapsedSeconds,
          savedAt: DateTime.now(),
        ),
        (progress) =>
            assigned.onProgress(progress.rounds, progress.elapsedSeconds),
      );
      return;
    }
    var resume = await _progressService.loadFor(
      userId: widget.userId,
      childId: widget.childId,
    );
    if (!mounted) return;
    if (resume == null && widget.resumeSaved) {
      AppSnackbar.warning(context, 'Ese avance ya no está disponible.');
      Navigator.of(context).pop();
      return;
    }

    if (resume != null && !widget.resumeSaved) {
      final continueTest = await ScreeningModals.confirmResume(
        context,
        completedTasks: resume.rounds.length,
        totalTasks: ScreeningTestController.totalTasks,
      );
      if (!mounted) return;
      if (continueTest == null) {
        Navigator.of(context).pop();
        return;
      }
      if (!continueTest) {
        await _progressService.clearFor(
          userId: widget.userId,
          childId: widget.childId,
        );
        resume = null;
      }
    }
    if (!mounted) return;
    if (resume == null) {
      await _progressService.save(
        ScreeningProgress(
          userId: widget.userId,
          childId: widget.childId,
          nextTask: 0,
          rounds: const [],
          elapsedSeconds: 0,
          savedAt: DateTime.now(),
        ),
      );
    }
    if (!mounted) return;
    _startController(resume, _progressService.save);
  }

  void _startController(
    ScreeningProgress? resume,
    void Function(ScreeningProgress) onProgress,
  ) {
    final controller =
        ScreeningTestController(
            userId: widget.userId,
            childId: widget.childId,
            resumeFrom: resume,
          )
          ..onShowPhaseIntro = _showPhaseIntro
          ..onFinished = _goToResults
          ..onProgressChanged = onProgress;

    setState(() => _controller = controller);
    controller.start();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _showPhaseIntro(
    int activityNumber,
    ScreeningPhaseConfig phase,
    bool isFirstOfType,
  ) async {
    if (!mounted) return;
    await ScreeningFlowController(context).runPhaseIntro(
      activityNumber: activityNumber,
      phase: phase,
      showInstructions: isFirstOfType,
    );
  }

  void _goToResults(ActivityRoundResult result) {
    if (!mounted) return;
    final assigned = ActivityProgressScope.of(context);
    if (assigned != null) {
      assigned.onFinish(result);
      return;
    }
    context.replaceScreen(
      RoundResultsScreen(
        result: result.inTaskOrder(),
        userId: widget.userId,
        childId: widget.childId,
        // Solo el test completo genera predicción del modelo ML.
        isScreening: true,
      ),
    );
  }

  Future<void> _confirmExit() async {
    if (_showingExitDialog) return;
    _showingExitDialog = true;
    try {
      final shouldExit = await ScreeningModals.confirmExit(context);
      if (shouldExit && mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      _showingExitDialog = false;
    }
  }

  Widget _buildPhaseView(ScreeningTestController controller) {
    return switch (controller.phase.phase) {
      ScreeningPhase.visual => VisualPhaseView(controller: controller),
      ScreeningPhase.auditory => SoundLetterPhaseView(controller: controller),
      ScreeningPhase.memory => MemoryPhaseView(controller: controller),
      ScreeningPhase.dictation => DictationPhaseView(controller: controller),
      ScreeningPhase.speed => SpeedPhaseView(controller: controller),
      ScreeningPhase.wrongLetter => WrongLetterPhaseView(
        controller: controller,
      ),
      ScreeningPhase.completeWord => CompleteWordPhaseView(
        controller: controller,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) {
      // Comprobando si hay un test reanudable (diálogo incluido).
      return const AppScaffold(
        accent: AppColors.screening,
        body: Center(child: CircularProgressIndicator()),
      );
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmExit();
      },
      child: AppScaffold(
        accent: AppColors.screening,
        body: ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            final showTask =
                !controller.modalActive && controller.taskInitialized;

            return AbsorbPointer(
              absorbing: controller.isProcessing,
              child: Stack(
                children: [
                  Column(
                    children: [
                      ScreenHeader(
                        title: 'Test de Cribado',
                        subtitle: controller.phase.label,
                        accent: AppColors.screening,
                        onBack: _confirmExit,
                      ),
                      ScreeningHud(
                        currentTask: controller.currentTask,
                        phase: controller.phase,
                        elapsedSeconds: controller.elapsedSeconds,
                      ),
                      Expanded(
                        // Cada intento entra con el mismo fade + slide, sea
                        // una tarea nueva o un reintento.
                        child: AnimatedSwitcher(
                          duration: AppMotion.slow,
                          switchInCurve: AppMotion.standard,
                          switchOutCurve: AppMotion.standard,
                          transitionBuilder: (child, animation) =>
                              FadeTransition(
                                opacity: animation,
                                child: SlideTransition(
                                  position: Tween<Offset>(
                                    begin: const Offset(0, 0.06),
                                    end: Offset.zero,
                                  ).animate(animation),
                                  // La vista saliente no registra toques.
                                  child: AnimatedBuilder(
                                    animation: animation,
                                    builder: (_, child) => IgnorePointer(
                                      ignoring:
                                          animation.status ==
                                          AnimationStatus.reverse,
                                      child: child,
                                    ),
                                    child: child,
                                  ),
                                ),
                              ),
                          child: !showTask
                              ? const SizedBox.expand(
                                  key: ValueKey('modal-active'),
                                )
                              : SingleChildScrollView(
                                  key: ValueKey(
                                    'task-${controller.presentation}',
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: AppSpacing.lg,
                                  ),
                                  child: _buildPhaseView(controller),
                                ),
                        ),
                      ),
                    ],
                  ),
                  // Confirma el registro sin calificar la respuesta del niño.
                  if (showTask)
                    Positioned.fill(
                      child: AnswerFeedbackOverlay(
                        show: controller.showFeedback,
                        neutral: true,
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
