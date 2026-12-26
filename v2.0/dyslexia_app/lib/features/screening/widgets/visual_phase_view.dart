import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../controllers/screening_test_controller.dart';
import 'instruction_panel.dart';
import 'letter_cell.dart';
import 'phase_layout.dart';

/// Fase visual (tareas 1-5): encontrar entre letras parecidas una igual a la
/// que muestra Lumi. La cuadrícula la genera el controller.
class VisualPhaseView extends StatelessWidget {
  final ScreeningTestController controller;

  const VisualPhaseView({super.key, required this.controller});

  static const double _gap = 8;

  @override
  Widget build(BuildContext context) {
    final task = controller.taskState;
    final accent = controller.phase.accent;
    final compact = PhaseLayout.isCompact(context);
    final gridSize = task['gridSize'] as Map;
    final rows = gridSize['rows'] as int;
    final cols = gridSize['cols'] as int;
    final letters = task['letters'] as List<String>;
    final cell = compact
        ? (rows <= 3 ? 64.0 : 58.0)
        : (rows <= 3 ? 104.0 : 88.0);

    return PhaseLayout(
      prompt: InstructionPanel(
        controller: controller,
        model: _ModelLetter(
          letter: task['target'] as String,
          size: compact ? 60 : 104,
        ),
      ),
      answers: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var row = 0; row < rows; row++)
            Padding(
              padding: EdgeInsets.only(top: row == 0 ? 0 : _gap),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var col = 0; col < cols; col++)
                    Padding(
                      padding: EdgeInsets.only(left: col == 0 ? 0 : _gap),
                      child: LetterCell(
                        text: letters[row * cols + col],
                        accent: accent,
                        width: cell,
                        height: cell,
                        fontSize: cell * 0.52,
                        onTap: () => controller.handleVisualTap(
                          letters[row * cols + col],
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
      help: PhaseHelpButton(controller: controller),
    );
  }
}

/// La letra que se busca, dentro de una lupa.
class _ModelLetter extends StatelessWidget {
  final String letter;
  final double size;

  const _ModelLetter({required this.letter, required this.size});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Letra que se busca',
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: const _LensPainter(),
          child: Padding(
            padding: EdgeInsets.only(right: size * .16, bottom: size * .16),
            child: Center(
              child: Text(
                letter,
                style: TextStyle(
                  fontSize: size * 0.46,
                  height: 1.1,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimaryLight,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LensPainter extends CustomPainter {
  const _LensPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final center = Offset(s * 0.42, s * 0.42);
    canvas.drawLine(
      Offset(s * 0.72, s * 0.72),
      Offset(s * 0.93, s * 0.93),
      Paint()
        ..color = AppColors.primaryDark
        ..strokeWidth = s * 0.12
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(center, s * 0.40, Paint()..color = Colors.white);
    canvas.drawCircle(
      center,
      s * 0.38,
      Paint()
        ..color = AppColors.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.06,
    );
  }

  @override
  bool shouldRepaint(_LensPainter old) => false;
}
