import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/kids/kids_mascot.dart';

/// Cabecera de la pantalla de resultados.
///
/// En los juegos de práctica la mascota celebra con un trofeo. En el cribado solo
/// confirma que la prueba terminó: felicitar ahí se leería como un buen
/// resultado, y la conclusión la da únicamente la evaluación.
class CelebrationHeader extends StatelessWidget {
  final String activityName;
  final int roundsCompleted;

  /// `false` en el cribado: sin mascota, trofeo ni felicitación.
  final bool celebrate;

  /// Versión reducida para celulares en horizontal.
  final bool compact;

  const CelebrationHeader({
    super.key,
    required this.activityName,
    required this.roundsCompleted,
    this.celebrate = true,
    this.compact = false,
  });

  static const double _trophySize = 96;
  static const double _trophyIconSize = 52;
  static const Duration _popDuration = Duration(milliseconds: 700);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final tint = celebrate ? AppColors.warning : AppColors.primary;
    final badge = compact ? 56.0 : _trophySize;
    final mascot = compact ? 76.0 : 128.0;
    // El cribado se cuenta en tareas y los juegos en rondas, como en el HUD.
    final unit = celebrate ? 'rondas' : 'tareas';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (celebrate)
          // La mascota festeja y lleva el trofeo a un lado.
          SizedBox(
            width: mascot * 1.3,
            height: mascot,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                KidsMascot(size: mascot, mood: MascotMood.cheer),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: mascot * 0.4,
                    height: mascot * 0.4,
                    decoration: BoxDecoration(
                      gradient: AppColors.gradientOf(tint),
                      shape: BoxShape.circle,
                      border: Border.all(color: colors.surface, width: 3),
                      boxShadow: AppShadows.medium(tint),
                    ),
                    child: Icon(
                      Icons.emoji_events_rounded,
                      size: mascot * 0.22,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          // Insignia con escala de entrada (única, sin loops).
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: _popDuration,
            curve: AppMotion.playful,
            builder: (context, value, child) =>
                Transform.scale(scale: value, child: child),
            child: Container(
              width: badge,
              height: badge,
              decoration: BoxDecoration(
                gradient: AppColors.gradientOf(tint),
                shape: BoxShape.circle,
                boxShadow: AppShadows.high(tint),
              ),
              child: Icon(
                Icons.assignment_turned_in_rounded,
                size: badge * _trophyIconSize / _trophySize,
                color: Colors.white,
              ),
            ),
          ),
        SizedBox(
          height: compact
              ? AppSpacing.sm
              : (celebrate ? AppSpacing.md : AppSpacing.xl),
        ),
        Text(
          celebrate ? '¡Lo lograste!' : 'Prueba completada',
          style:
              (compact
                      ? theme.textTheme.titleLarge
                      : theme.textTheme.headlineMedium)
                  ?.copyWith(fontWeight: FontWeight.w800),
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
        // En celular, tras un juego, el alto es para las estrellas: las
        // rondas ya se ven en el detalle.
        if (!(compact && celebrate)) ...[
          SizedBox(height: compact ? AppSpacing.sm : AppSpacing.md),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: compact ? AppSpacing.xs : AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              borderRadius: AppRadius.pillAll,
            ),
            child: Text(
              compact
                  ? '$roundsCompleted $unit'
                  : '$roundsCompleted $unit completadas',
              style: theme.textTheme.labelLarge?.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
