import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Feedback al responder. En práctica puede indicar acierto/error; con
/// [neutral] solo confirma que se registró el toque, como requiere el cribado.
///
/// Colócalo encima del área de juego dentro de un Stack:
/// ```dart
/// AnswerFeedbackOverlay(show: _showFeedback, correct: _wasCorrect)
/// ```
class AnswerFeedbackOverlay extends StatelessWidget {
  final bool show;
  final bool correct;
  final bool neutral;

  const AnswerFeedbackOverlay({
    super.key,
    required this.show,
    this.correct = false,
    this.neutral = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = neutral
        ? AppColors.info
        : (correct ? AppColors.success : AppColors.error);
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
              child: Semantics(
                label: neutral
                    ? 'Respuesta registrada'
                    : (correct ? 'Correcto' : 'Inténtalo de nuevo'),
                excludeSemantics: true,
                child: Icon(
                  neutral
                      ? Icons.touch_app_rounded
                      : (correct ? Icons.check_rounded : Icons.close_rounded),
                  color: Colors.white,
                  size: 64,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
