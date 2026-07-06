import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

/// Tarjeta grande que revela un elemento de la secuencia a memorizar.
///
/// El cambio de elemento usa un AnimatedSwitcher (fade + scale) barato,
/// sin controllers por tarjeta. Debajo, puntos de progreso de la secuencia.
class SequenceRevealCard extends StatelessWidget {
  /// Elemento actual a mostrar.
  final String element;

  /// Posición 1-based dentro de la secuencia.
  final int position;

  /// Longitud total de la secuencia.
  final int total;

  const SequenceRevealCard({
    super.key,
    required this.element,
    required this.position,
    required this.total,
  });

  static const double _cardSize = 160;
  static const double _elementFontSize = 72;
  static const double _dotSize = 14;
  static const double _pendingDotAlpha = 0.2;

  @override
  Widget build(BuildContext context) {
    const accent = AppColors.activityMemory;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedSwitcher(
          duration: AppMotion.base,
          switchInCurve: AppMotion.playful,
          switchOutCurve: AppMotion.standard,
          transitionBuilder: (child, animation) => ScaleTransition(
            scale: animation,
            child: FadeTransition(opacity: animation, child: child),
          ),
          child: Container(
            key: ValueKey('$position-$element'),
            width: _cardSize,
            height: _cardSize,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: AppColors.gradientOf(accent),
              shape: BoxShape.circle,
              boxShadow: AppShadows.high(accent),
            ),
            child: Text(
              element,
              style: const TextStyle(
                fontSize: _elementFontSize,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xxl),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < total; i++) ...[
              if (i > 0) const SizedBox(width: AppSpacing.sm),
              AnimatedContainer(
                duration: AppMotion.base,
                curve: AppMotion.standard,
                width: _dotSize,
                height: _dotSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < position
                      ? accent
                      : accent.withValues(alpha: _pendingDotAlpha),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
