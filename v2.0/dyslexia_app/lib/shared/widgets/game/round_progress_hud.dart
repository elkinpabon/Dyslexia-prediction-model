import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// HUD superior común a todas las actividades de juego:
/// chip de ronda, barra de progreso animada y chip opcional de tiempo/score.
class RoundProgressHud extends StatelessWidget {
  final int currentRound;
  final int totalRounds;
  final Color accent;

  /// Chips extra a la derecha (tiempo, aciertos…). Usa [HudChip].
  final List<Widget> trailing;

  /// Ancho desde el que todo va en una sola fila.
  final double rowBreakpoint;

  /// Nombre de cada paso: «Ronda» en los juegos y «Tarea» en el cribado,
  /// igual que en el resto de pantallas.
  final String unit;

  const RoundProgressHud({
    super.key,
    required this.currentRound,
    required this.totalRounds,
    required this.accent,
    this.trailing = const [],
    this.rowBreakpoint = 680,
    this.unit = 'Ronda',
  });

  @override
  Widget build(BuildContext context) {
    final round = HudChip(
      icon: Icons.flag_rounded,
      label: '$unit $currentRound/$totalRounds',
      color: accent,
    );
    final progress = AnimatedProgressBar(
      value: totalRounds == 0 ? 0 : currentRound / totalRounds,
      color: accent,
      height: 8,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= rowBreakpoint) {
          return Row(
            spacing: AppSpacing.lg,
            children: [
              round,
              Expanded(child: progress),
              ...trailing,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [round, ...trailing],
            ),
            const SizedBox(height: AppSpacing.xs),
            progress,
          ],
        );
      },
    );
  }
}

/// Chip de información del HUD (ronda, tiempo, puntos).
class HudChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const HudChip({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: AppMotion.base,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: AppRadius.pillAll,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: AppSpacing.sm),
          Text(
            label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Barra de progreso redondeada con animación implícita al cambiar valor.
class AnimatedProgressBar extends StatelessWidget {
  final double value;
  final Color color;
  final double height;

  const AnimatedProgressBar({
    super.key,
    required this.value,
    required this.color,
    this.height = 12,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: AppRadius.pillAll,
      child: Container(
        height: height,
        color: color.withValues(alpha: 0.15),
        alignment: Alignment.centerLeft,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: value.clamp(0.0, 1.0)),
          duration: AppMotion.slow,
          curve: AppMotion.standard,
          builder: (context, animated, _) => FractionallySizedBox(
            widthFactor: animated,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: AppColors.gradientOf(color),
                borderRadius: AppRadius.pillAll,
              ),
              child: SizedBox(height: height),
            ),
          ),
        ),
      ),
    );
  }
}
