import 'package:flutter/material.dart';

import '../controllers/screening_test_controller.dart';
import 'instruction_panel.dart';
import 'option_grid.dart';
import 'phase_layout.dart';

/// Fase de dictado (tareas 16-20): Lumi dice una palabra y el niño elige cómo
/// se escribe entre 4 opciones ortográficas.
class DictationPhaseView extends StatelessWidget {
  final ScreeningTestController controller;

  const DictationPhaseView({super.key, required this.controller});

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
          onPressed: controller.playDictationWord,
        ),
      ),
      answers: OptionGrid(
        options: task['options'] as List<String>,
        accent: controller.phase.accent,
        width: compact ? 148 : 260,
        height: compact ? 84 : 116,
        fontSize: compact ? 30 : 46,
        onPick: task['played'] == true && !playing
            ? controller.handleDictationTap
            : null,
      ),
      help: PhaseHelpButton(controller: controller),
    );
  }
}
