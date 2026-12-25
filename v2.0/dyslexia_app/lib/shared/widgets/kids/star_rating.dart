import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Premio de una actividad en estrellas (de 1 a [total]).
///
/// Las estrellas ganadas aparecen una tras otra con un rebote; las demás
/// quedan en gris. Un niño entiende «dos estrellas» mejor que «63 %».
class StarRating extends StatelessWidget {
  final int stars;
  final int total;
  final double size;

  const StarRating({
    super.key,
    required this.stars,
    this.total = 3,
    this.size = 44,
  });

  /// Estrellas que corresponden a una precisión de 0 a 1. Terminar la
  /// actividad siempre da al menos una.
  static int forAccuracy(double accuracy) {
    if (accuracy >= 0.85) return 3;
    if (accuracy >= 0.6) return 2;
    return 1;
  }

  static const Duration _pop = Duration(milliseconds: 450);
  static const Duration _stagger = Duration(milliseconds: 220);

  @override
  Widget build(BuildContext context) {
    final off = context.colors.border;
    return Semantics(
      label: '$stars de $total estrellas',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < total; i++)
            Padding(
              // La del centro va un poco más alta, como una medalla.
              padding: EdgeInsets.only(
                left: size * 0.04,
                right: size * 0.04,
                bottom: i == total ~/ 2 ? size * 0.25 : 0,
              ),
              child: i < stars
                  ? TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: _pop + _stagger * i,
                      curve: Interval(
                        (_stagger * i).inMilliseconds /
                            (_pop + _stagger * i).inMilliseconds,
                        1,
                        curve: AppMotion.playful,
                      ),
                      builder: (context, value, child) =>
                          Transform.scale(scale: value, child: child),
                      child: Icon(
                        Icons.star_rounded,
                        size: size,
                        color: AppColors.sunny,
                        shadows: [
                          Shadow(
                            color: AppColors.warning.withValues(alpha: 0.45),
                            blurRadius: size * 0.18,
                            offset: Offset(0, size * 0.05),
                          ),
                        ],
                      ),
                    )
                  : Icon(Icons.star_rounded, size: size, color: off),
            ),
        ],
      ),
    );
  }
}
