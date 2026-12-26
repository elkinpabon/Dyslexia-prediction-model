import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../controllers/screening_test_controller.dart';
import 'instruction_panel.dart';
import 'letter_cell.dart';
import 'phase_layout.dart';

/// Fase de completar palabra (tareas 29-32): elegir la letra que falta en el
/// hueco de la palabra.
class CompleteWordPhaseView extends StatelessWidget {
  final ScreeningTestController controller;

  const CompleteWordPhaseView({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final task = controller.taskState;
    final accent = controller.phase.accent;
    final compact = PhaseLayout.isCompact(context);
    final word = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final letter in (task['incomplete'] as String).split(''))
          _WordPiece(letter: letter, accent: accent, size: compact ? 48 : 96),
      ],
    );
    return PhaseLayout(
      prompt: InstructionPanel(controller: controller),
      answers: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          word,
          SizedBox(height: compact ? AppSpacing.xl : AppSpacing.huge),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final letter in task['options'] as List<String>)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: LetterCell(
                    text: letter,
                    accent: accent,
                    width: compact ? 68 : 116,
                    height: compact ? 72 : 120,
                    fontSize: compact ? 36 : 60,
                    onTap: () => controller.handleCompleteWordTap(letter),
                  ),
                ),
            ],
          ),
        ],
      ),
      help: PhaseHelpButton(controller: controller),
    );
  }
}

/// Letra de la palabra, o el hueco de la que falta.
class _WordPiece extends StatelessWidget {
  final String letter;
  final Color accent;
  final double size;

  const _WordPiece({
    required this.letter,
    required this.accent,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final missing = letter == '_';
    return Semantics(
      label: missing ? 'espacio vacío' : letter,
      excludeSemantics: true,
      child: Container(
        width: size,
        height: size * 1.1,
        margin: const EdgeInsets.symmetric(horizontal: 3),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: missing ? accent.withValues(alpha: 0.18) : colors.surface,
          borderRadius: AppRadius.mdAll,
          border: Border.all(
            color: missing ? accent : colors.border,
            width: missing ? 4 : 1.6,
          ),
        ),
        child: Text(
          missing ? '' : letter,
          style: TextStyle(
            fontSize: size * 0.56,
            height: 1.1,
            fontWeight: FontWeight.w800,
            color: colors.textPrimary,
          ),
        ),
      ),
    );
  }
}
