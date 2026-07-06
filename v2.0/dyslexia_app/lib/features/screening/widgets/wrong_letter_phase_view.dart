import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../controllers/screening_test_controller.dart';
import '../models/screening_phase.dart';
import 'instruction_panel.dart';
import 'letter_cell.dart';

/// Fase de letra intrusa (tareas 36-41): tocar la letra que no pertenece
/// a la palabra mostrada.
class WrongLetterPhaseView extends StatelessWidget {
  final ScreeningTestController controller;

  const WrongLetterPhaseView({super.key, required this.controller});

  // Tamaños según longitud de la palabra (idéntico criterio al original).
  double _width(int length) => length <= 5 ? 56 : (length <= 7 ? 48 : 42);
  double _height(int length) => length <= 5 ? 72 : (length <= 7 ? 64 : 56);
  double _fontSize(int length) => length <= 5 ? 36 : (length <= 7 ? 32 : 28);

  @override
  Widget build(BuildContext context) {
    final task = controller.taskState;
    final phase = ScreeningPhases.of(ScreeningPhase.wrongLetter);
    final instruction = task['instruction'] as String;
    final word = task['word'] as String;
    final letters = word.split('');

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        InstructionPanel(
          icon: Icons.search_rounded,
          accent: phase.accent,
          text: instruction,
        ),
        const SizedBox(height: AppSpacing.xxl),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.xs,
          children: List.generate(letters.length, (index) {
            return LetterCell(
              text: letters[index],
              accent: phase.accent,
              width: _width(letters.length),
              height: _height(letters.length),
              fontSize: _fontSize(letters.length),
              onTap: () => controller.handleWrongLetterTap(index),
            );
          }),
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
