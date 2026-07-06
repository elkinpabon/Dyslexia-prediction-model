import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Indicador visual de riesgo: barra con gradiente semántico
/// (verde = sin riesgo → rojo = con riesgo) y marcador animado
/// que se posiciona una sola vez según la probabilidad.
class RiskGauge extends StatelessWidget {
  /// Probabilidad de dislexia en porcentaje (0–100).
  final double probabilityPercent;

  const RiskGauge({super.key, required this.probabilityPercent});

  static const double _barHeight = 48;
  static const double _pinSize = 34;
  static const Duration _duration = Duration(milliseconds: 1200);
  static const double _percentMax = 100;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final fraction = (probabilityPercent / _percentMax).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Indicador de riesgo',
          textAlign: TextAlign.center,
          style: theme.textTheme.labelLarge?.copyWith(
            color: colors.textSecondary,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.1,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return SizedBox(
              height: _barHeight,
              child: Stack(
                children: [
                  // Barra de gradiente semántico (izquierda sin riesgo,
                  // derecha con riesgo).
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: AppRadius.mdAll,
                        gradient: const LinearGradient(
                          colors: [
                            AppColors.success,
                            AppColors.warning,
                            AppColors.error,
                          ],
                        ),
                        boxShadow: AppShadows.low(Colors.black),
                      ),
                    ),
                  ),
                  // Línea de referencia central (50 %).
                  Positioned.fill(
                    child: Center(
                      child: Container(
                        width: 2,
                        color: Colors.black.withValues(alpha: 0.3),
                      ),
                    ),
                  ),
                  // Marcador animado (entrada única, sin loops).
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: fraction),
                    duration: _duration,
                    curve: AppMotion.emphasized,
                    builder: (context, value, child) => Positioned(
                      left: ((width - _pinSize) * value)
                          .clamp(0.0, width - _pinSize),
                      top: 0,
                      bottom: 0,
                      child: child!,
                    ),
                    child: Center(
                      child: Icon(
                        Icons.location_pin,
                        size: _pinSize,
                        color: Colors.white,
                        shadows: [
                          Shadow(
                            color: Colors.black.withValues(alpha: 0.5),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'SIN RIESGO',
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppColors.success,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              'CON RIESGO',
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppColors.error,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
