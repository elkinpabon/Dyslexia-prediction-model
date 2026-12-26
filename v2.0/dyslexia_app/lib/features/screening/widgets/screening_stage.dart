import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../controllers/screening_test_controller.dart';
import '../models/screening_phase.dart';
import 'complete_word_phase_view.dart';
import 'dictation_phase_view.dart';
import 'memory_phase_view.dart';
import 'phase_layout.dart';
import 'phase_scene.dart';
import 'screening_hud.dart';
import 'sound_letter_phase_view.dart';
import 'speed_phase_view.dart';
import 'visual_phase_view.dart';
import 'wrong_letter_phase_view.dart';

/// Lo que el niño ve durante una tarea del cribado: el recorrido, Lumi y la
/// vista de la fase actual, siempre completa en pantalla.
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

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final showTask = !controller.modalActive && controller.taskInitialized;

        return PhaseScene(
          accent: controller.phase.accent,
          child: SafeArea(
            child: AbsorbPointer(
              absorbing: controller.isProcessing,
              child: Stack(
                children: [
                  Column(
                    children: [
                      ScreeningTopBar(
                        onBack: onBack,
                        journey: controller.journey,
                        current: controller.phase,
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
                              : FitToScreen(
                                  key: ValueKey(
                                    'task-${controller.presentation}',
                                  ),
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
            ),
          ),
        );
      },
    );
  }
}

/// Salir y recorrido, iguales en la explicación y en las tareas.
class ScreeningTopBar extends StatelessWidget {
  final VoidCallback onBack;
  final List<JourneyStop> journey;
  final ScreeningPhaseConfig current;

  const ScreeningTopBar({
    super.key,
    required this.onBack,
    required this.journey,
    required this.current,
  });

  @override
  Widget build(BuildContext context) {
    final compact = PhaseLayout.isCompact(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        compact ? AppSpacing.md : AppSpacing.xxl,
        compact ? AppSpacing.xs : AppSpacing.lg,
        compact ? AppSpacing.lg : AppSpacing.xxxl,
        0,
      ),
      child: Row(
        children: [
          SceneBackButton(onBack: onBack, label: 'Salir de la prueba'),
          SizedBox(width: compact ? AppSpacing.lg : AppSpacing.xxxl),
          Expanded(
            child: ScreeningHud(
              journey: journey,
              current: current,
              dense: compact,
            ),
          ),
        ],
      ),
    );
  }
}

class SceneBackButton extends StatelessWidget {
  final VoidCallback onBack;
  final String label;

  const SceneBackButton({super.key, required this.onBack, required this.label});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      label: label,
      child: TapScale(
        onTap: onBack,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: colors.surface,
            shape: BoxShape.circle,
            border: Border.all(color: colors.border),
          ),
          child: Icon(
            Icons.arrow_back_rounded,
            color: colors.textPrimary,
            size: 22,
          ),
        ),
      ),
    );
  }
}
