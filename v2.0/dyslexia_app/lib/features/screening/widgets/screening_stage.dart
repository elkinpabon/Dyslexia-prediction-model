import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../controllers/screening_test_controller.dart';
import '../models/screening_phase.dart';
import 'complete_word_phase_view.dart';
import 'dictation_phase_view.dart';
import 'memory_phase_view.dart';
import 'phase_layout.dart';
import 'screening_hud.dart';
import 'sound_letter_phase_view.dart';
import 'speed_phase_view.dart';
import 'visual_phase_view.dart';
import 'wrong_letter_phase_view.dart';

/// Lo que el niño ve durante una tarea del cribado: cabecera, progreso y la
/// vista de la fase actual, siempre completa en pantalla.
///
/// En un celular horizontal la cabecera y el progreso comparten una sola
/// fila para dejar el alto a la tarea.
class ScreeningStage extends StatelessWidget {
  final ScreeningTestController controller;
  final VoidCallback onBack;

  const ScreeningStage({
    super.key,
    required this.controller,
    required this.onBack,
  });

  Widget _phaseView() {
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

  List<Widget> _chrome(BuildContext context) {
    final hud = ScreeningHud(
      currentTask: controller.currentTask,
      phase: controller.phase,
      elapsedSeconds: controller.elapsedSeconds,
      dense: PhaseLayout.isCompact(context),
    );
    if (!PhaseLayout.isCompact(context)) {
      return [
        ScreenHeader(
          title: 'Prueba de cribado',
          subtitle: controller.phase.label,
          accent: AppColors.screening,
          onBack: onBack,
        ),
        hud,
      ];
    }
    final colors = context.colors;
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          0,
        ),
        child: Row(
          children: [
            Semantics(
              button: true,
              label: 'Salir de la prueba',
              child: TapScale(
                onTap: onBack,
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: AppRadius.mdAll,
                    border: Border.all(color: colors.border),
                  ),
                  child: Icon(
                    Icons.arrow_back_rounded,
                    color: colors.textPrimary,
                    size: 22,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(child: hud),
          ],
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final showTask = !controller.modalActive && controller.taskInitialized;

        return AbsorbPointer(
          absorbing: controller.isProcessing,
          child: Stack(
            children: [
              Column(
                children: [
                  ..._chrome(context),
                  Expanded(
                    // Cada intento entra con el mismo fade + slide, sea
                    // una tarea nueva o un reintento.
                    child: AnimatedSwitcher(
                      duration: AppMotion.slow,
                      switchInCurve: AppMotion.standard,
                      switchOutCurve: AppMotion.standard,
                      transitionBuilder: (child, animation) => FadeTransition(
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
                                  animation.status == AnimationStatus.reverse,
                              child: child,
                            ),
                            child: child,
                          ),
                        ),
                      ),
                      child: !showTask
                          ? const SizedBox.expand(key: ValueKey('modal-active'))
                          : FitToScreen(
                              key: ValueKey('task-${controller.presentation}'),
                              child: _phaseView(),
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
    );
  }
}
