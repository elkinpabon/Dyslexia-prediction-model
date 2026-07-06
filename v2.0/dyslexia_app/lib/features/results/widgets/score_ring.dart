import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Anillo de puntuación animado: se dibuja una sola vez de 0 al valor final.
///
/// Usa [TweenAnimationBuilder] + [CustomPaint]; el color del anillo es
/// semántico según la precisión alcanzada.
class ScoreRing extends StatelessWidget {
  /// Valor entre 0 y 1 (precisión promedio).
  final double value;
  final String label;
  final double size;

  const ScoreRing({
    super.key,
    required this.value,
    this.label = 'Precisión',
    this.size = _defaultSize,
  });

  static const double _defaultSize = 200;
  static const double _strokeWidth = 16;
  static const Duration _duration = Duration(milliseconds: 1200);

  /// Umbrales visuales de la precisión (solo color del anillo).
  static const double _goodAccuracy = 0.7;
  static const double _mediumAccuracy = 0.4;

  Color get _ringColor {
    if (value >= _goodAccuracy) return AppColors.success;
    if (value >= _mediumAccuracy) return AppColors.warning;
    return AppColors.error;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final color = _ringColor;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.clamp(0.0, 1.0)),
      duration: _duration,
      curve: AppMotion.emphasized,
      builder: (context, animated, _) {
        return SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _RingPainter(
              progress: animated,
              color: color,
              trackColor: color.withValues(alpha: 0.15),
              strokeWidth: _strokeWidth,
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${(animated * 100).toStringAsFixed(0)}%',
                    style: theme.textTheme.displaySmall?.copyWith(
                      color: color,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    label,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color trackColor;
  final double strokeWidth;

  const _RingPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;

    final track = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, track);

    if (progress > 0) {
      final arc = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        arc,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.strokeWidth != strokeWidth;
}
