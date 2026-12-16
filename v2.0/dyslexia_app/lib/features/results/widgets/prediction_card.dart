import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/activity_result.dart';
import '../../../shared/widgets/widgets.dart';
import 'risk_gauge.dart';

/// Card de la evaluación del modelo de IA (sección de predicción).
///
/// Interpreta el nivel de riesgo (Bajo/Medio/Alto) con color semántico
/// y presenta un texto claro para los padres. Preserva toda la información
/// de la pantalla original: resultado SÍ/NO, probabilidad, confianza,
/// indicador de riesgo y notas del modelo.
class PredictionCard extends StatelessWidget {
  final ActivityResult result;

  const PredictionCard({super.key, required this.result});

  static const double _resultIconSize = 56;
  static const double _riskIconSize = 30;
  static const double _percentMax = 100;

  static const String _riskLow = 'Bajo';
  static const String _riskMedium = 'Medio';
  static const String _riskHigh = 'Alto';

  /// Nivel de riesgo: usa el que envía el backend y, si falta, lo deriva
  /// de la probabilidad con los umbrales globales de la app.
  String get _riskLevel {
    final fromBackend = result.details['risk_level'] as String?;
    if (fromBackend != null && fromBackend.isNotEmpty) return fromBackend;
    final fraction = result.probability / _percentMax;
    if (fraction < AppConstants.lowRiskThreshold) return _riskLow;
    if (fraction < AppConstants.highRiskThreshold) return _riskMedium;
    return _riskHigh;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;

    final positive = result.result == 'SÍ';
    final resultColor = positive ? AppColors.error : AppColors.success;

    final riskLevel = _riskLevel;
    final (riskColor, riskIcon) = switch (riskLevel) {
      _riskHigh => (AppColors.error, Icons.error_rounded),
      _riskMedium => (AppColors.warning, Icons.warning_rounded),
      _ => (AppColors.success, Icons.check_circle_rounded),
    };

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Encabezado del resultado.
          Icon(
            positive ? Icons.warning_amber_rounded : Icons.check_circle_rounded,
            size: _resultIconSize,
            color: resultColor,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Evaluación del Modelo IA',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge?.copyWith(
              color: resultColor,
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
                color: resultColor.withValues(alpha: 0.15),
                borderRadius: AppRadius.pillAll,
              ),
              child: Text(
                result.result,
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: resultColor,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          // Texto claro para los padres.
          Text(
            positive
                ? 'El cribado señaló un posible riesgo de dislexia. Este resultado no es '
                    'un diagnóstico: le recomendamos consultarlo con un '
                    'especialista.'
                : 'El cribado no generó una alerta. Esto no descarta la dislexia. '
                    'Si persisten las dificultades, consulte con un especialista.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          // Probabilidad prominente.
          Container(
            padding: const EdgeInsets.all(AppSpacing.xl),
            decoration: BoxDecoration(
              color: resultColor.withValues(alpha: 0.1),
              borderRadius: AppRadius.lgAll,
              border: Border.all(color: resultColor, width: 2),
            ),
            child: Column(
              children: [
                Text(
                  'PROBABILIDAD DE DISLEXIA',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: resultColor,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  '${result.probability.toStringAsFixed(1)}%',
                  style: theme.textTheme.displayMedium?.copyWith(
                    color: resultColor,
                    fontWeight: FontWeight.w800,
                    height: 1,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: resultColor,
                    borderRadius: AppRadius.pillAll,
                  ),
                  child: Text(
                    positive ? 'EN RIESGO' : 'SIN RIESGO',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xxl),
          RiskGauge(probabilityPercent: result.probability),
          const SizedBox(height: AppSpacing.xl),
          // Probabilidad y confianza.
          Row(
            children: [
              Expanded(
                child: _MlStat(
                  label: 'Probabilidad',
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
          const SizedBox(height: AppSpacing.xl),
          // Nivel de riesgo interpretado (Bajo/Medio/Alto).
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: riskColor.withValues(alpha: 0.1),
              borderRadius: AppRadius.mdAll,
              border: Border.all(color: riskColor, width: 2),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(riskIcon, color: riskColor, size: _riskIconSize),
                const SizedBox(width: AppSpacing.md),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Nivel de riesgo',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                    Text(
                      riskLevel.toUpperCase(),
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: riskColor,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Recomendación interpretable del backend para la familia.
          if (result.details['recommendation'] != null) ...[
            const SizedBox(height: AppSpacing.lg),
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: riskColor.withValues(alpha: 0.08),
                borderRadius: AppRadius.mdAll,
                border: Border.all(color: riskColor.withValues(alpha: 0.3)),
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

  const _MlStat({
    required this.label,
    required this.value,
    required this.icon,
  });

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
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
