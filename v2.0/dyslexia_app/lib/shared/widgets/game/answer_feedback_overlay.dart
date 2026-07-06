import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Flash de feedback al responder: círculo verde (✓) o rojo (✗) que
/// aparece con pop y se desvanece. Controlado por [show] + [correct].
///
/// Colócalo encima del área de juego dentro de un Stack:
/// ```dart
/// AnswerFeedbackOverlay(show: _showFeedback, correct: _wasCorrect)
/// ```
class AnswerFeedbackOverlay extends StatelessWidget {
  final bool show;
  final bool correct;

  const AnswerFeedbackOverlay({
    super.key,
    required this.show,
    required this.correct,
  });

  @override
  Widget build(BuildContext context) {
    final color = correct ? AppColors.success : AppColors.error;
    return IgnorePointer(
      child: AnimatedOpacity(
        duration: AppMotion.base,
        opacity: show ? 1 : 0,
        child: Center(
          child: AnimatedScale(
            duration: AppMotion.base,
            curve: AppMotion.playful,
            scale: show ? 1 : 0.6,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                boxShadow: AppShadows.high(color),
              ),
              child: Icon(
                correct ? Icons.check_rounded : Icons.close_rounded,
                color: Colors.white,
                size: 64,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
