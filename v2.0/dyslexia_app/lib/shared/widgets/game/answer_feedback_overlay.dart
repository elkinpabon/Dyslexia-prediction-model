import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/services/audio/sound_effects.dart';

/// Feedback al responder. En práctica anima al niño: una estrella y
/// «¡Muy bien!» al acertar, «¡Casi!» en naranja al fallar (se entiende que
/// no fue correcto sin el rojo de un error). Con [neutral] solo confirma
/// que se registró el toque, igual al acertar que al fallar, como requiere
/// el cribado.
///
/// Al aparecer suena el acierto o el fallo; con [neutral] no suena nada.
///
/// Colócalo encima del área de juego dentro de un Stack:
/// ```dart
/// AnswerFeedbackOverlay(show: _showFeedback, correct: _wasCorrect)
/// ```
class AnswerFeedbackOverlay extends StatefulWidget {
  final bool show;
  final bool correct;
  final bool neutral;

  const AnswerFeedbackOverlay({
    super.key,
    required this.show,
    this.correct = false,
    this.neutral = false,
  });

  /// Lo que se le dice al niño en los juegos.
  static const String correctLabel = '¡Muy bien!';
  static const String incorrectLabel = '¡Casi!';

  @override
  State<AnswerFeedbackOverlay> createState() => _AnswerFeedbackOverlayState();
}

class _AnswerFeedbackOverlayState extends State<AnswerFeedbackOverlay> {
  static const double _badge = 112;
  static const double _iconSize = 64;

  bool get show => widget.show;
  bool get correct => widget.correct;
  bool get neutral => widget.neutral;

  @override
  void didUpdateWidget(AnswerFeedbackOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (show && !oldWidget.show && !neutral) {
      SoundEffects.play(correct ? Sfx.success : Sfx.oops);
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = neutral
        ? AppColors.info
        : (correct ? AppColors.success : AppColors.warning);
    final label = neutral
        ? null
        : (correct
              ? AnswerFeedbackOverlay.correctLabel
              : AnswerFeedbackOverlay.incorrectLabel);
    return IgnorePointer(
      child: AnimatedOpacity(
        duration: AppMotion.base,
        opacity: show ? 1 : 0,
        child: Center(
          child: AnimatedScale(
            duration: AppMotion.base,
            curve: AppMotion.playful,
            scale: show ? 1 : 0.6,
            child: Semantics(
              label: label ?? 'Respuesta registrada',
              excludeSemantics: true,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: _badge,
                    height: _badge,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      boxShadow: AppShadows.high(color),
                    ),
                    child: Icon(
                      neutral
                          ? Icons.touch_app_rounded
                          : (correct
                                ? Icons.star_rounded
                                : Icons.close_rounded),
                      color: Colors.white,
                      size: _iconSize,
                    ),
                  ),
                  if (label != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                        vertical: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: context.colors.surface,
                        borderRadius: AppRadius.pillAll,
                        boxShadow: AppShadows.low(color),
                      ),
                      child: Text(
                        label,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: color,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
