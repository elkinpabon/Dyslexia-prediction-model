import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/activity_result.dart';
import '../../../shared/widgets/widgets.dart';
import 'risk_gauge.dart';

/// Card de la evaluación del modelo de IA (sección de predicción).
///
/// Muestra una sola conclusión, el nivel que asignó el modelo, para que la
/// familia no reciba mensajes opuestos. Si el resultado no es concluyente
/// omite la probabilidad, porque ese número no estima nada.
class PredictionCard extends StatelessWidget {
  final ActivityResult result;

  const PredictionCard({super.key, required this.result});

  static const double _resultIconSize = 56;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;

    final level = result.riskLevel;
    final (color, icon) = switch (level) {
      RiskLevel.low => (AppColors.success, Icons.check_circle_rounded),
      RiskLevel.medium => (AppColors.warning, Icons.warning_rounded),
      RiskLevel.high => (AppColors.error, Icons.error_rounded),
      _ => (AppColors.info, Icons.help_rounded),
    };
    final summary = result.isInconclusive
        ? 'Con estas respuestas no se puede estimar el riesgo.'
        : result.result == 'SÍ'
        ? 'El cribado señaló un posible riesgo de dislexia. No es un '
              'diagnóstico: le recomendamos consultarlo con un especialista.'
        : level == RiskLevel.medium
        ? 'Hay algunos indicadores, aunque no alcanzan el umbral de alerta.'
        : 'Las respuestas no alcanzaron el umbral de alerta.';

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(icon, size: _resultIconSize, color: color),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Evaluación del Modelo IA',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xl,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: AppRadius.pillAll,
              ),
              child: Text(
                result.isInconclusive
                    ? 'RESULTADO NO CONCLUYENTE'
                    : 'RIESGO ${level.toUpperCase()}',
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            summary,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.textPrimary,
            ),
          ),
          if (!result.isInconclusive) ...[
            const SizedBox(height: AppSpacing.xl),
            RiskGauge(level: level),
            const SizedBox(height: AppSpacing.xl),
            Row(
              children: [
                Expanded(
                  child: _MlStat(
                    label: 'Probabilidad estimada',
                    value: '${result.probability.toStringAsFixed(1)}%',
                    icon: Icons.analytics_rounded,
                  ),
                ),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  child: _MlStat(
                    label: 'Confianza',
                    value: '${result.confidence.toStringAsFixed(1)}%',
                    icon: Icons.verified_rounded,
                  ),
                ),
              ],
            ),
          ],
          // Recomendación interpretable del backend para la familia.
          if (result.details['recommendation'] != null) ...[
            const SizedBox(height: AppSpacing.lg),
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.08),
                borderRadius: AppRadius.mdAll,
                border: Border.all(color: color.withValues(alpha: 0.3)),
              ),
              child: Text(
                result.details['recommendation'] as String,
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Resultado orientativo del modelo de cribado'
            '${result.details['model_version'] != null ? ' v${result.details['model_version']}' : ''}'
            ' — no constituye un diagnóstico.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.textSecondary,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }
}

class _MlStat extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _MlStat({required this.label, required this.value, required this.icon});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colors.surfaceAlt,
        borderRadius: AppRadius.mdAll,
      ),
      child: Column(
        children: [
          Icon(icon, color: AppColors.info, size: 26),
          const SizedBox(height: AppSpacing.sm),
          Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(
              color: AppColors.info,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
