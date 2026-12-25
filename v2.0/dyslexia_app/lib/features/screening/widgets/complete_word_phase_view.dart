import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../controllers/screening_test_controller.dart';
import '../models/screening_phase.dart';
import 'instruction_panel.dart';
import 'phase_layout.dart';

/// Fase de completar palabra (tareas 42-47): elegir la letra que falta
/// para completar la palabra mostrada.
class CompleteWordPhaseView extends StatelessWidget {
  final ScreeningTestController controller;

  const CompleteWordPhaseView({super.key, required this.controller});

  static const double _optionSize = 84;

  @override
  Widget build(BuildContext context) {
    final task = controller.taskState;
    final phase = ScreeningPhases.of(ScreeningPhase.completeWord);
    final instruction = task['instruction'] as String;
    final incomplete = task['incomplete'] as String;
    final options = task['options'] as List;

    final compact = PhaseLayout.isCompact(context);

    return PhaseLayout(
      prompt: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InstructionPanel(
            icon: Icons.edit_rounded,
            accent: phase.accent,
            text: instruction,
          ),
          SizedBox(height: compact ? AppSpacing.md : AppSpacing.xxl),
          // Palabra incompleta, protagonista y con letter-spacing generoso.
          AppCard(
            padding: EdgeInsets.symmetric(
              horizontal: AppSpacing.xxxl,
              vertical: compact ? AppSpacing.md : AppSpacing.xl,
            ),
            child: Text(
              incomplete,
              style: TextStyle(
                fontSize: 44,
                fontWeight: FontWeight.w800,
                color: phase.accent,
                letterSpacing: 3,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
      answers: Wrap(
        spacing: AppSpacing.md,
        runSpacing: AppSpacing.md,
        alignment: WrapAlignment.center,
        children: [
          for (final letter in options)
            OptionTile(
              text: letter as String,
              accent: phase.accent,
              fontSize: 36,
              width: _optionSize,
              height: _optionSize,
              onTap: () => controller.handleCompleteWordTap(letter),
            ),
        ],
      ),
      help: PhaseHelpButton(
        helpText: phase.helpText,
        accent: phase.accent,
        onSpeak: controller.speakHelp,
      ),
    );
  }
}
