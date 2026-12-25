import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

/// Banner de instrucción por fase (instrucciones simples, sin TTS):
/// icono + texto grandes con el color de la actividad de memoria.
class MemoryPhaseBanner extends StatelessWidget {
  final IconData icon;
  final String text;

  const MemoryPhaseBanner({super.key, required this.icon, required this.text});

  static const double _iconSize = 32;
  static const double _borderAlpha = 0.35;
  static const double _fillAlpha = 0.10;
  static const double _borderWidth = 1.6;

  @override
  Widget build(BuildContext context) {
    const accent = AppColors.activityMemory;
    final compact = context.isCompactLandscape;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: compact
          ? const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.md,
            )
          : const EdgeInsets.symmetric(
              horizontal: AppSpacing.xxl,
              vertical: AppSpacing.lg,
            ),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: _fillAlpha),
        borderRadius: AppRadius.lgAll,
        border: Border.all(
          color: accent.withValues(alpha: _borderAlpha),
          width: _borderWidth,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: compact ? 26 : _iconSize, color: accent),
          const SizedBox(width: AppSpacing.md),
          Flexible(
            child: AnimatedSwitcher(
              duration: AppMotion.base,
              switchInCurve: AppMotion.standard,
              switchOutCurve: AppMotion.standard,
              child: Text(
                text,
                textAlign: TextAlign.center,
                key: ValueKey(text),
                style: (compact ? textTheme.titleMedium : textTheme.titleLarge)
                    ?.copyWith(color: accent, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
