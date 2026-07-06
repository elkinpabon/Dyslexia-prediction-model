import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/widgets.dart';

/// Panel lateral de la actividad: muestra la letra objetivo en grande
/// y las métricas en vivo de la ronda (toques, aciertos, errores).
class TargetLetterPanel extends StatelessWidget {
  final String targetLetter;
  final Color accent;
  final int clicks;
  final int hits;
  final int misses;

  const TargetLetterPanel({
    super.key,
    required this.targetLetter,
    required this.accent,
    required this.clicks,
    required this.hits,
    required this.misses,
  });

  static const double _letterCircleSize = 110;
  static const double _letterFontSize = 56;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;

    return Container(
      padding: AppSpacing.card,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: accent.withValues(alpha: 0.35), width: 2),
        boxShadow: AppShadows.low(accent),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'Busca todas las letras:',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              color: colors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          // Cambio de letra con transición suave entre rondas.
          AnimatedSwitcher(
            duration: AppMotion.slow,
            switchInCurve: AppMotion.playful,
            child: Container(
              key: ValueKey(targetLetter),
              width: _letterCircleSize,
              height: _letterCircleSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: AppColors.gradientOf(accent),
                boxShadow: AppShadows.high(accent),
              ),
              alignment: Alignment.center,
              child: Text(
                targetLetter.toUpperCase(),
                style: const TextStyle(
                  fontSize: _letterFontSize,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xxl),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            alignment: WrapAlignment.center,
            children: [
              HudChip(
                icon: Icons.touch_app_rounded,
                label: '$clicks',
                color: AppColors.info,
              ),
              HudChip(
                icon: Icons.check_circle_rounded,
                label: '$hits',
                color: AppColors.success,
              ),
              HudChip(
                icon: Icons.cancel_rounded,
                label: '$misses',
                color: AppColors.error,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
