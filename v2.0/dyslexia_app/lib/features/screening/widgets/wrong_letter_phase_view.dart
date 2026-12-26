import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../controllers/screening_test_controller.dart';
import 'instruction_panel.dart';
import 'letter_cell.dart';
import 'phase_layout.dart';

/// Fase de letra intrusa (tareas 25-28): tocar la letra que no pertenece a la
/// palabra mostrada.
class WrongLetterPhaseView extends StatelessWidget {
  final ScreeningTestController controller;

  const WrongLetterPhaseView({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final letters = (controller.taskState['word'] as String).split('');
    final compact = PhaseLayout.isCompact(context);
    return PhaseLayout(
      gap: AppSpacing.huge,
      prompt: InstructionPanel(controller: controller),
      answers: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var index = 0; index < letters.length; index++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: LetterCell(
                text: letters[index],
                accent: controller.phase.accent,
                width: compact ? 48 : 112,
                height: compact ? 76 : 140,
                fontSize: compact ? 34 : 68,
                onTap: () => controller.handleWrongLetterTap(index),
              ),
            ),
        ],
      ),
      help: PhaseHelpButton(controller: controller),
    );
  }
}
