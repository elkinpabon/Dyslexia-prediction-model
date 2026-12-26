import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../controllers/screening_test_controller.dart';
import 'instruction_panel.dart';
import 'letter_cell.dart';
import 'phase_layout.dart';

/// Fase de velocidad y gramática (tareas 21-24): leer una oración y decidir
/// si está bien escrita. Lumi nunca la lee en voz alta.
class SpeedPhaseView extends StatelessWidget {
  final ScreeningTestController controller;

  const SpeedPhaseView({super.key, required this.controller});

  static const String correctLabel = 'Está bien';
  static const String errorLabel = 'Tiene un error';

  @override
  Widget build(BuildContext context) {
    final accent = controller.phase.accent;
    final colors = context.colors;
    final compact = PhaseLayout.isCompact(context);
    final sentence = Container(
      constraints: const BoxConstraints(maxWidth: 820),
      padding: EdgeInsets.all(compact ? AppSpacing.lg : AppSpacing.xxxl),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: accent, width: 3),
      ),
      child: Text(
        controller.taskState['sentence'] as String,
        style: TextStyle(
          fontSize: compact ? 22 : 36,
          fontWeight: FontWeight.w600,
          height: 1.6,
          letterSpacing: 0.8,
          color: colors.textPrimary,
        ),
        textAlign: TextAlign.center,
      ),
    );
    // Los dos botones son iguales: ni el color ni un icono sugieren cuál es.
    Widget answer(String label, bool saysCorrect) => LetterCell(
      text: label,
      accent: accent,
      width: compact ? 150 : 280,
      height: compact ? 68 : 104,
      fontSize: compact ? 18 : 28,
      onTap: () => controller.handleSpeedAnswer(saysCorrect),
    );
    final answers = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        answer(correctLabel, true),
        SizedBox(width: compact ? AppSpacing.md : AppSpacing.xxxl),
        answer(errorLabel, false),
      ],
    );

    return PhaseLayout(
      prompt: InstructionPanel(controller: controller),
      answers: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          sentence,
          SizedBox(height: compact ? AppSpacing.lg : AppSpacing.xxxl),
          answers,
        ],
      ),
      help: PhaseHelpButton(controller: controller),
    );
  }
}
