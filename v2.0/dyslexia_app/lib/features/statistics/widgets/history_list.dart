import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/activity_result.dart';
import '../../../data/models/round_data.dart';
import 'activity_style.dart';

/// Card expandible del historial general (resultados por rondas).
///
/// Conserva los detalles de la versión anterior: clicks totales, aciertos,
/// errores y duración.
class HistoryRoundCard extends StatelessWidget {
  final ActivityRoundResult result;

  const HistoryRoundCard({super.key, required this.result});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final style = ActivityStyle.of(result.activityId);
    final endTime = result.endTime;
    final date = '${endTime.day}/${endTime.month}/${endTime.year}';
    final time = '${endTime.hour.toString().padLeft(2, '0')}:'
        '${endTime.minute.toString().padLeft(2, '0')}';
    final durationLabel = '${result.totalDuration.inMinutes}:'
        '${(result.totalDuration.inSeconds % 60).toString().padLeft(2, '0')}';

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: colors.border),
        boxShadow: AppShadows.low(Colors.black),
      ),
      child: Material(
        color: Colors.transparent,
        child: ExpansionTile(
          shape: const Border(),
          collapsedShape: const Border(),
          leading: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: style.color.withValues(alpha: 0.12),
              borderRadius: AppRadius.mdAll,
            ),
            child: Icon(style.icon, color: style.color, size: 24),
          ),
          title: Text(
            result.activityName,
            style: theme.textTheme.titleSmall,
          ),
          subtitle: Text(
            '$date • $time',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.textSecondary,
            ),
          ),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${(result.averageAccuracy * 100).toStringAsFixed(1)}%',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: ActivityStyle.accuracyColor(result.averageAccuracy),
                ),
              ),
              Text(
                '${result.rounds.length} rondas',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              child: Column(
                children: [
                  _DetailRow(label: 'Clicks totales', value: '${result.totalClicks}'),
                  _DetailRow(label: 'Aciertos', value: '${result.totalHits}'),
                  _DetailRow(label: 'Errores', value: '${result.totalMisses}'),
                  _DetailRow(label: 'Duración', value: durationLabel),
                  // TODO: Agregar mlResult cuando se integre con la pantalla
                  // de resultados de ronda.
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: context.colors.textSecondary,
            ),
          ),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Fila del historial de un niño (resultados de predicción ML).
///
/// Muestra el nivel que asignó el modelo, la confianza, la duración y la
/// fecha relativa. [onShare] genera el informe PDF
/// del cribado para compartirlo con el especialista.
class ChildHistoryTile extends StatelessWidget {
  final ActivityResult result;
  final VoidCallback? onShare;

  const ChildHistoryTile({super.key, required this.result, this.onShare});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final style = ActivityStyle.of(result.activityId);
    final (statusColor, statusIcon) = switch (result.riskLevel) {
      RiskLevel.low => (AppColors.success, Icons.check_circle_rounded),
      RiskLevel.medium => (AppColors.warning, Icons.warning_amber_rounded),
      RiskLevel.high => (AppColors.error, Icons.warning_amber_rounded),
      _ => (AppColors.info, Icons.help_rounded),
    };

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: colors.border),
        boxShadow: AppShadows.low(Colors.black),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.12),
              borderRadius: AppRadius.mdAll,
            ),
            child: Icon(
              statusIcon,
              color: statusColor,
              size: 24,
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        style.label,
                        style: theme.textTheme.titleSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xs / 2,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.12),
                        borderRadius: AppRadius.pillAll,
                      ),
                      child: Text(
                        result.isInconclusive
                            ? result.riskLevel
                            : 'Riesgo ${result.riskLevel.toLowerCase()}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: statusColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '${result.isInconclusive ? '' : 'Confianza: ${result.confidence.toStringAsFixed(1)}% • '}'
                  'Tiempo: ${result.duration.inSeconds}s',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Text(
            formatRelativeDate(result.timestamp),
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.textSecondary,
            ),
          ),
          if (onShare != null) ...[
            const SizedBox(width: AppSpacing.sm),
            IconButton(
              onPressed: onShare,
              tooltip: 'Compartir informe PDF',
              icon: Icon(
                Icons.picture_as_pdf_rounded,
                color: colors.textSecondary,
                size: 22,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Fecha relativa en español ("Hoy 10:30", "Ayer", "Hace 3 días", "d/m/a").
/// Misma lógica que la versión anterior de la pantalla.
String formatRelativeDate(DateTime date) {
  final now = DateTime.now();
  final diff = now.difference(date);

  if (diff.inDays == 0) {
    return 'Hoy ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
  } else if (diff.inDays == 1) {
    return 'Ayer';
  } else if (diff.inDays < 7) {
    return 'Hace ${diff.inDays} días';
  }
  return '${date.day}/${date.month}/${date.year}';
}
