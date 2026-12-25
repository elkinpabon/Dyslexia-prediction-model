import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../controllers/screening_test_controller.dart';
import '../models/screening_phase.dart';
import 'instruction_panel.dart';
import 'phase_layout.dart';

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

    final compact = PhaseLayout.isCompact(context);

    return PhaseLayout(
      gap: AppSpacing.xxxl,
      prompt: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InstructionPanel(
            icon: Icons.speed_rounded,
            accent: phase.accent,
            text: instruction,
          ),
          SizedBox(height: compact ? AppSpacing.md : AppSpacing.xxl),
          // Oración a evaluar, grande y con buen interlineado.
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _sentenceMaxWidth),
            child: AppCard(
              padding: EdgeInsets.all(compact ? AppSpacing.lg : AppSpacing.xxl),
              child: Text(
                sentence,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  height: compact ? 1.5 : 1.8,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ],
      ),
      answers: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _JudgementButton(
              label: 'SIN ERROR',
              // Mismo icono en ambos: un visto en uno sugeriría la respuesta.
              icon: Icons.text_fields_rounded,
              color: phase.accent,
              compact: compact,
              onTap: () => controller.handleSpeedAnswer(true),
            ),
            SizedBox(width: compact ? AppSpacing.lg : AppSpacing.xxxl),
            _JudgementButton(
              label: 'CON ERROR',
              icon: Icons.text_fields_rounded,
              color: phase.accent,
              compact: compact,
              onTap: () => controller.handleSpeedAnswer(false),
            ),
          ],
        ),
      ),
      help: PhaseHelpButton(
        helpText: phase.helpText,
        accent: phase.accent,
        onSpeak: controller.speakHelp,
      ),
    );
  }
}

/// Botón gigante de veredicto (sí/no) apto para niños.
class _JudgementButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final bool compact;

  const _JudgementButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return TapScale(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? AppSpacing.xxl : AppSpacing.huge,
          vertical: compact ? AppSpacing.lg : AppSpacing.xxl,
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
