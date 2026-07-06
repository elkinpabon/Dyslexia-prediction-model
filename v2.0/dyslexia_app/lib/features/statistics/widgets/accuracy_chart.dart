import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Punto de la serie temporal de precisión.
class ProgressPoint {
  final DateTime date;

  /// Valor 0..1.
  final double value;

  const ProgressPoint({required this.date, required this.value});
}

/// Estilo compartido de ejes/tooltips para las gráficas de esta feature.
abstract final class _ChartStyle {
  static const double axisFontSize = 11;
  static const double axisReservedLeft = 40;
  static const double axisReservedBottom = 30;

  static TextStyle axisLabel(BuildContext context) => TextStyle(
        fontSize: axisFontSize,
        color: context.colors.textSecondary,
      );

  static FlGridData grid(BuildContext context) => FlGridData(
        show: true,
        drawVerticalLine: false,
        getDrawingHorizontalLine: (_) => FlLine(
          color: context.colors.border,
          strokeWidth: 1,
        ),
      );

  static TextStyle tooltipText(BuildContext context) => TextStyle(
        color: context.colors.textPrimary,
        fontWeight: FontWeight.w600,
        fontSize: 12,
      );
}

/// Gráfica de barras: precisión promedio (0..1) por actividad, ordenada de
/// mayor a menor. Misma información que la versión anterior, re-estilizada
/// con los tokens del design system.
class AccuracyBarChart extends StatelessWidget {
  /// Etiqueta de actividad -> precisión promedio (0..1).
  final Map<String, double> averageByActivity;
  final Color barColor;

  const AccuracyBarChart({
    super.key,
    required this.averageByActivity,
    this.barColor = AppColors.primary,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final sortedEntries = averageByActivity.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: 1.0,
        barTouchData: BarTouchData(
          enabled: true,
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => colors.surfaceAlt,
            getTooltipItem: (group, groupIndex, rod, rodIndex) =>
                BarTooltipItem(
              '${sortedEntries[group.x].key}\n'
              '${(rod.toY * 100).toStringAsFixed(1)}%',
              _ChartStyle.tooltipText(context),
            ),
          ),
        ),
        titlesData: FlTitlesData(
          show: true,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                if (value.toInt() >= sortedEntries.length) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: Text(
                    sortedEntries[value.toInt()].key,
                    style: _ChartStyle.axisLabel(context),
                  ),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: _ChartStyle.axisReservedLeft,
              getTitlesWidget: (value, meta) => Text(
                '${(value * 100).toInt()}%',
                style: _ChartStyle.axisLabel(context),
              ),
            ),
          ),
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
        ),
        gridData: _ChartStyle.grid(context),
        borderData: FlBorderData(show: false),
        barGroups: List.generate(sortedEntries.length, (index) {
          return BarChartGroupData(
            x: index,
            barRods: [
              BarChartRodData(
                toY: sortedEntries[index].value,
                color: barColor,
                width: 24,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppRadius.sm),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}

/// Gráfica de línea: evolución de la precisión (0..1) en el tiempo.
/// Conserva los mismos datos que la versión anterior (una muestra por
/// actividad completada, ordenadas cronológicamente).
class ProgressLineChart extends StatelessWidget {
  final List<ProgressPoint> points;
  final Color lineColor;

  const ProgressLineChart({
    super.key,
    required this.points,
    this.lineColor = AppColors.primary,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    if (points.length < 2) {
      return Center(
        child: Text(
          'Necesitas más actividades para ver el progreso',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: colors.textSecondary,
              ),
        ),
      );
    }

    return LineChart(
      LineChartData(
        gridData: _ChartStyle.grid(context),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => colors.surfaceAlt,
            getTooltipItems: (touchedSpots) => touchedSpots
                .map(
                  (spot) => LineTooltipItem(
                    '${(spot.y * 100).toStringAsFixed(1)}%',
                    _ChartStyle.tooltipText(context),
                  ),
                )
                .toList(),
          ),
        ),
        titlesData: FlTitlesData(
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: _ChartStyle.axisReservedBottom,
              getTitlesWidget: (value, meta) {
                final index = value.toInt();
                if (index >= points.length || value != index.toDouble()) {
                  return const SizedBox.shrink();
                }
                final date = points[index].date;
                return Text(
                  '${date.day}/${date.month}',
                  style: _ChartStyle.axisLabel(context),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: _ChartStyle.axisReservedLeft,
              getTitlesWidget: (value, meta) => Text(
                '${(value * 100).toInt()}%',
                style: _ChartStyle.axisLabel(context),
              ),
            ),
          ),
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
        ),
        borderData: FlBorderData(show: false),
        minY: 0,
        maxY: 1,
        lineBarsData: [
          LineChartBarData(
            spots: List.generate(
              points.length,
              (index) => FlSpot(index.toDouble(), points[index].value),
            ),
            isCurved: true,
            color: lineColor,
            barWidth: 3,
            dotData: const FlDotData(show: true),
            belowBarData: BarAreaData(
              show: true,
              color: lineColor.withValues(alpha: 0.12),
            ),
          ),
        ],
      ),
    );
  }
}
