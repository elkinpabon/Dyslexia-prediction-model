import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Cabecera celebratoria de la pantalla de resultados.
///
/// Trofeo con entrada "playful" (una sola vez), mensaje de felicitación
/// y chip con el número de rondas completadas.
class CelebrationHeader extends StatelessWidget {
  final String activityName;
  final int roundsCompleted;

  const CelebrationHeader({
    super.key,
    required this.activityName,
    required this.roundsCompleted,
  });

  static const double _trophySize = 96;
  static const double _trophyIconSize = 52;
  static const Duration _popDuration = Duration(milliseconds: 700);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Trofeo con escala de entrada (celebración única, sin loops).
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: _popDuration,
          curve: AppMotion.playful,
          builder: (context, value, child) =>
              Transform.scale(scale: value, child: child),
          child: Container(
            width: _trophySize,
            height: _trophySize,
            decoration: BoxDecoration(
              gradient: AppColors.gradientOf(AppColors.warning),
              shape: BoxShape.circle,
              boxShadow: AppShadows.high(AppColors.warning),
            ),
            child: const Icon(
              Icons.emoji_events_rounded,
              size: _trophyIconSize,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        Text(
          '¡Lo lograste!',
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          activityName,
          style: theme.textTheme.titleMedium?.copyWith(
            color: colors.textSecondary,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.md),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.12),
            borderRadius: AppRadius.pillAll,
          ),
          child: Text(
            '$roundsCompleted tareas completadas',
            style: theme.textTheme.labelLarge?.copyWith(
              color: AppColors.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
