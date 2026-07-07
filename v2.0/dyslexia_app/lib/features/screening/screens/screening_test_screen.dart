import 'package:flutter/material.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/round_data.dart';
import '../../../shared/widgets/widgets.dart';
import '../../results/screens/round_results_screen.dart';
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

  const ScreeningTestScreen({
    super.key,
    required this.userId,
    required this.childId,
  });

  @override
  State<ScreeningTestScreen> createState() => _ScreeningTestScreenState();
}

class _ScreeningTestScreenState extends State<ScreeningTestScreen> {
  late final ScreeningTestController _controller;

  @override
  void initState() {
    super.initState();
    _controller = ScreeningTestController(
      userId: widget.userId,
      childId: widget.childId,
    )
      ..onShowPhaseIntro = _showPhaseIntro
      ..onFinished = _goToResults;

    // El modal de la primera fase se muestra tras el primer frame,
    // igual que en el flujo original.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.start();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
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
    context.replaceScreen(
      RoundResultsScreen(
        result: result,
        userId: widget.userId,
        childId: widget.childId,
        // Solo el test completo genera predicción del modelo ML.
        isScreening: true,
      ),
    );
  }

  Future<void> _confirmExit() async {
    final shouldExit = await ScreeningModals.confirmExit(context);
    if (shouldExit && mounted) {
      Navigator.of(context).pop();
    }
  }

  Widget _buildPhaseView() {
    return switch (_controller.phase.phase) {
      ScreeningPhase.visual => VisualPhaseView(controller: _controller),
      ScreeningPhase.auditory => SoundLetterPhaseView(controller: _controller),
      ScreeningPhase.memory => MemoryPhaseView(controller: _controller),
      ScreeningPhase.dictation => DictationPhaseView(controller: _controller),
      ScreeningPhase.speed => SpeedPhaseView(controller: _controller),
      ScreeningPhase.wrongLetter =>
        WrongLetterPhaseView(controller: _controller),
      ScreeningPhase.completeWord =>
        CompleteWordPhaseView(controller: _controller),
    };
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmExit();
      },
      child: AppScaffold(
        accent: AppColors.screening,
        body: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) {
            final showTask =
                !_controller.modalActive && _controller.taskInitialized;

            return LoadingOverlay(
              isLoading: _controller.isProcessing,
              child: Stack(
                children: [
                  Column(
                    children: [
                      ScreenHeader(
                        title: 'Test de Cribado',
                        subtitle: _controller.phase.label,
                        accent: AppColors.screening,
                        onBack: _confirmExit,
                      ),
                      ScreeningHud(
                        currentTask: _controller.currentTask,
                        phase: _controller.phase,
                        elapsedSeconds: _controller.elapsedSeconds,
                      ),
                      Expanded(
                        // Transición animada entre mini-tareas: cada cambio
                        // de currentTask entra con fade + slide.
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
                              child: child,
                            ),
                          ),
                          child: !showTask
                              ? const SizedBox.expand(
                                  key: ValueKey('modal-active'),
                                )
                              : SingleChildScrollView(
                                  key: ValueKey(
                                    'task-${_controller.currentTask}',
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: AppSpacing.lg,
                                  ),
                                  child: _buildPhaseView(),
                                ),
                        ),
                      ),
                    ],
                  ),
                  // Flash de acierto/error (no bloquea la interacción).
                  if (showTask)
                    Positioned.fill(
                      child: AnswerFeedbackOverlay(
                        show: _controller.showFeedback,
                        correct: _controller.lastAnswerCorrect,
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
