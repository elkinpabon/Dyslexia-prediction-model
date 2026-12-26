import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/activity_result.dart';
import '../../../shared/widgets/widgets.dart';
import 'activity_style.dart';

/// Desglose de desempeño por actividad para un niño: una card por actividad
/// con su identidad de color, número de evaluaciones y promedio.
///
/// Promedio de `probability` por `activityId`. Es una probabilidad de
/// riesgo, no una nota: el distintivo usa un color neutro.
class ActivityBreakdown extends StatelessWidget {
  final Map<String, List<ActivityResult>> byActivity;

  const ActivityBreakdown({super.key, required this.byActivity});

  @override
  Widget build(BuildContext context) {
    final entries = byActivity.entries.toList();

    return Column(
      children: [
        for (var index = 0; index < entries.length; index++) ...[
          if (index > 0) const SizedBox(height: AppSpacing.md),
          FadeSlideIn.staggered(
            index: index,
            child: _ActivityBreakdownTile(
              activityId: entries[index].key,
              results: entries[index].value,
            ),
          ),
        ],
      ],
    );
  }
}

class _ActivityBreakdownTile extends StatelessWidget {
  final String activityId;
  final List<ActivityResult> results;

  const _ActivityBreakdownTile({
    required this.activityId,
    required this.results,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final style = ActivityStyle.of(activityId);
    final average =
        results.fold<double>(0, (sum, r) => sum + r.probability) /
        results.length;
    const badgeColor = AppColors.info;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: style.color.withValues(alpha: 0.12),
              borderRadius: AppRadius.mdAll,
            ),
            child: Icon(style.icon, color: style.color, size: 24),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(style.label, style: theme.textTheme.titleSmall),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  results.length == 1
                      ? '1 evaluación'
                      : '${results.length} evaluaciones',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: badgeColor,
              borderRadius: AppRadius.smAll,
            ),
            child: Text(
              '${average.toStringAsFixed(1)}%',
              style: theme.textTheme.labelLarge?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
