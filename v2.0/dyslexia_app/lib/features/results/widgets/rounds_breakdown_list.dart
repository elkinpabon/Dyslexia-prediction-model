import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/round_data.dart';
import '../../../shared/widgets/widgets.dart';

/// Detalle por ronda: clicks, aciertos, fallos y barra de precisión.
///
/// Preserva la información del detalle original (clicks | aciertos | fallos
/// más el porcentaje de precisión con color semántico por ronda).
class RoundsBreakdownList extends StatelessWidget {
  final List<RoundData> rounds;

  const RoundsBreakdownList({super.key, required this.rounds});

  /// Umbral visual: precisión "buena" por ronda (mismo criterio que la
  /// pantalla original).
  static const double _goodAccuracy = 0.7;
  static const double _badgeSize = 40;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Detalle de rondas',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          for (var i = 0; i < rounds.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.md),
            _RoundRow(round: rounds[i]),
          ],
        ],
      ),
    );
  }
}

class _RoundRow extends StatelessWidget {
  final RoundData round;

  const _RoundRow({required this.round});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final accuracyColor = round.accuracy >= RoundsBreakdownList._goodAccuracy
        ? AppColors.success
        : AppColors.warning;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.surfaceAlt,
        borderRadius: AppRadius.mdAll,
      ),
      child: Row(
        children: [
          Container(
            width: RoundsBreakdownList._badgeSize,
            height: RoundsBreakdownList._badgeSize,
            decoration: const BoxDecoration(
              color: AppColors.primary,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              '${round.roundNumber}',
              style: theme.textTheme.titleSmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Clicks: ${round.clicks}  ·  Aciertos: ${round.hits}  ·  Fallos: ${round.misses}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                AnimatedProgressBar(
                  value: round.accuracy,
                  color: accuracyColor,
                  height: 8,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Text(
            '${(round.accuracy * 100).toStringAsFixed(0)}%',
            style: theme.textTheme.titleSmall?.copyWith(
              color: accuracyColor,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
