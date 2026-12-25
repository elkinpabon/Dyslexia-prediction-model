import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../logic/speed_rounds_logic.dart';

/// Tarjeta de resultado de la ronda: errores encontrados, falsos
/// positivos y precisión, con color según el desempeño.
class RoundResultCard extends StatelessWidget {
  final SpellingEvaluation evaluation;

  const RoundResultCard({super.key, required this.evaluation});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final color = evaluation.isSuccess ? AppColors.success : AppColors.warning;
    final accuracyPercent = (evaluation.accuracy * 100).toStringAsFixed(0);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xl,
        vertical: AppSpacing.lg,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: color, width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            evaluation.isSuccess
                ? Icons.check_circle_rounded
                : Icons.info_rounded,
            size: 36,
            color: color,
          ),
          const SizedBox(width: AppSpacing.lg),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Errores encontrados: ${evaluation.hits} de ${evaluation.totalErrors}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  'Falsos positivos: ${evaluation.falsePositives} · '
                  'Precisión: $accuracyPercent%',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
