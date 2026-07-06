import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../controllers/screening_test_controller.dart';
import '../models/screening_phase.dart';
import 'instruction_panel.dart';

/// Fase de velocidad/gramática (tareas 32-35): leer una oración y decidir
/// si es correcta o incorrecta.
class SpeedPhaseView extends StatelessWidget {
  final ScreeningTestController controller;

  const SpeedPhaseView({super.key, required this.controller});

  static const double _sentenceMaxWidth = 640;

  @override
  Widget build(BuildContext context) {
    final task = controller.taskState;
    final phase = ScreeningPhases.of(ScreeningPhase.speed);
    final instruction = task['instruction'] as String;
    final sentence = task['sentence'] as String;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        InstructionPanel(
          icon: Icons.speed_rounded,
          accent: phase.accent,
          text: instruction,
        ),
        const SizedBox(height: AppSpacing.xxl),
        // Oración a evaluar, grande y con buen interlineado.
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _sentenceMaxWidth),
          child: AppCard(
            padding: const EdgeInsets.all(AppSpacing.xxl),
            child: Text(
              sentence,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    height: 1.8,
                  ),
              textAlign: TextAlign.center,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xxxl),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _JudgementButton(
              label: 'CORRECTA',
              icon: Icons.check_circle_rounded,
              color: AppColors.success,
              onTap: () => controller.handleSpeedAnswer(true),
            ),
            const SizedBox(width: AppSpacing.xxxl),
            _JudgementButton(
              label: 'INCORRECTA',
              icon: Icons.cancel_rounded,
              color: AppColors.error,
              onTap: () => controller.handleSpeedAnswer(false),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xxl),
        PhaseHelpButton(
          helpText: phase.helpText,
          accent: phase.accent,
          onSpeak: controller.speakHelp,
        ),
      ],
    );
  }
}

/// Botón gigante de veredicto (sí/no) apto para niños.
class _JudgementButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _JudgementButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TapScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.huge,
          vertical: AppSpacing.xxl,
        ),
        decoration: BoxDecoration(
          gradient: AppColors.gradientOf(color),
          borderRadius: AppRadius.lgAll,
          boxShadow: AppShadows.high(color),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: Colors.white),
            const SizedBox(height: AppSpacing.sm),
            Text(
              label,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
