import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../controllers/screening_test_controller.dart';
import '../models/screening_phase.dart';
import 'instruction_panel.dart';
import 'letter_cell.dart';

/// Fase visual (tareas 0-7): encontrar la letra objetivo en una cuadrícula
/// de letras similares. La cuadrícula la genera el controller.
class VisualPhaseView extends StatelessWidget {
  final ScreeningTestController controller;

  const VisualPhaseView({super.key, required this.controller});

  // Tamaños de celda/fuente según densidad de la cuadrícula (como el
  // original: cuadrículas grandes → celdas más pequeñas).
  static const double _cellSpacing = 4;

  double _cellSize(int rows) =>
      rows <= 3 ? 60 : (rows == 4 ? 50 : (rows == 5 ? 42 : 36));

  double _fontSize(int rows) =>
      rows <= 3 ? 32 : (rows == 4 ? 26 : (rows == 5 ? 22 : 18));

  @override
  Widget build(BuildContext context) {
    final task = controller.taskState;
    final phase = ScreeningPhases.of(ScreeningPhase.visual);
    final target = task['target'] as String;
    final instruction = task['instruction'] as String;
    final gridSize = task['gridSize'] as Map;
    final rows = gridSize['rows'] as int;
    final cols = gridSize['cols'] as int;
    final letters = task['letters'] as List<String>;

    final cellSize = _cellSize(rows);
    final fontSize = _fontSize(rows);

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        InstructionPanel(
          icon: Icons.visibility_rounded,
          accent: phase.accent,
          text: '$instruction: "$target"',
        ),
        const SizedBox(height: AppSpacing.lg),
        Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: cols * (cellSize + _cellSpacing + 2),
              maxHeight: rows * (cellSize + _cellSpacing + 2),
            ),
            child: GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                childAspectRatio: 1,
                crossAxisSpacing: _cellSpacing,
                mainAxisSpacing: _cellSpacing,
              ),
              itemCount: letters.length,
              itemBuilder: (context, index) => LetterCell(
                text: letters[index],
                accent: phase.accent,
                fontSize: fontSize,
                onTap: () => controller.handleVisualTap(letters[index]),
              ),
            ),
          ),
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
