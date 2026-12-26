import 'package:flutter/material.dart';

import '../controllers/screening_test_controller.dart';
import 'instruction_panel.dart';
import 'option_grid.dart';
import 'phase_layout.dart';

/// Fase auditiva (tareas 6-10): Lumi dice una letra y el niño la elige.
class SoundLetterPhaseView extends StatelessWidget {
  final ScreeningTestController controller;

  const SoundLetterPhaseView({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final task = controller.taskState;
    final playing = task['playing'] == true;
    final compact = PhaseLayout.isCompact(context);
    return PhaseLayout(
      prompt: InstructionPanel(
        controller: controller,
        action: ReplayButton(
          playing: playing,
          onPressed: controller.playAuditorySound,
        ),
      ),
      answers: OptionGrid(
        options: task['options'] as List<String>,
        accent: controller.phase.accent,
        width: compact ? 120 : 184,
        height: compact ? 96 : 140,
        fontSize: compact ? 48 : 72,
        onPick: task['played'] == true && !playing
            ? controller.handleAuditoryTap
            : null,
      ),
      help: PhaseHelpButton(controller: controller),
    );
  }
}
