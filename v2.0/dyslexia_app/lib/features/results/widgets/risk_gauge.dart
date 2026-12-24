import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/activity_result.dart';

/// Indicador de riesgo por niveles: resalta el nivel que asignó el modelo.
///
/// No sitúa la probabilidad en una escala de 0 a 100 %, porque los cortes
/// del modelo son mucho más bajos y un riesgo alto parecería leve.
class RiskGauge extends StatelessWidget {
  final String level;

  const RiskGauge({super.key, required this.level});

  static const _levels = {
    RiskLevel.low: AppColors.success,
    RiskLevel.medium: AppColors.warning,
    RiskLevel.high: AppColors.error,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;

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
        Row(
          children: [
            for (final MapEntry(key: name, value: color) in _levels.entries)
              Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: name == level
                        ? color
                        : color.withValues(alpha: 0.15),
                    borderRadius: AppRadius.mdAll,
                  ),
                  child: Text(
                    name,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: name == level
                          ? Colors.white
                          : colors.textSecondary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
