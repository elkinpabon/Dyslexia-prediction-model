import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/activity_result.dart';
import '../../../data/models/child_profile.dart';
import '../../../data/services/db/database_service.dart';
import '../../../shared/widgets/widgets.dart';
import '../widgets/accuracy_chart.dart';
import '../widgets/activity_breakdown.dart';
import '../widgets/chart_card.dart';
import '../widgets/history_list.dart';
import '../widgets/stat_summary_card.dart';

/// Pantalla de Estadísticas del Niño: resumen (KPIs, evolución y desglose
/// por actividad) e historial de resultados cargados desde
/// [DatabaseService.getChildActivityResults].
class ChildStatisticsScreen extends StatefulWidget {
  final ChildProfile child;
  final String childId;

  const ChildStatisticsScreen({
    super.key,
    required this.child,
    required this.childId,
  });

  @override
  State<ChildStatisticsScreen> createState() => _ChildStatisticsScreenState();
}

class _ChildStatisticsScreenState extends State<ChildStatisticsScreen>
    with SingleTickerProviderStateMixin {
  static const int _tabCount = 2;

  late TabController _tabController;
  late DatabaseService _dbService;
  List<ActivityResult> _allResults = [];
  bool _isLoading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _dbService = DatabaseService();
    _tabController = TabController(length: _tabCount, vsync: this);
    _loadResults();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadResults() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      // Cargar resultados de rondas completadas
      final results = await _dbService.getChildActivityResults(widget.childId);

      if (!mounted) return;
      setState(() {
        _allResults = results;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error loading results: $e');
      if (!mounted) return;
      setState(() {
        _error = e;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      appBar: AppBar(
        title: Text('Estadísticas de ${widget.child.name}'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Resumen'),
            Tab(text: 'Historial'),
          ],
        ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) return const SkeletonList();
    if (_error != null) {
      return ErrorState(
        title: 'No pudimos cargar los resultados',
        message: 'Ocurrió un problema al consultar la base de datos.',
        onRetry: _loadResults,
      );
    }
    if (_allResults.isEmpty) {
      return EmptyState(
        icon: Icons.bar_chart_rounded,
        title: '${widget.child.name} aún no tiene resultados',
        message:
            'Los resultados aparecerán aquí después de completar actividades.',
      );
    }
    return TabBarView(
      controller: _tabController,
      children: [
        _SummaryTab(results: _allResults),
        _HistoryTab(results: _allResults),
      ],
    );
  }
}

// ============================================================
// RESUMEN - KPIs, evolución y desglose por actividad
// ============================================================
class _SummaryTab extends StatelessWidget {
  final List<ActivityResult> results;

  const _SummaryTab({required this.results});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final totalActivities = results.length;
    final averageAccuracy =
        results.fold<double>(0, (sum, r) => sum + r.probability) /
            totalActivities;
    final totalTime = results.fold<Duration>(
      Duration.zero,
      (sum, r) => sum + r.duration,
    );

    // Agrupar por actividad
    final byActivity = <String, List<ActivityResult>>{};
    for (final result in results) {
      (byActivity[result.activityId] ??= []).add(result);
    }

    // Evolución de la probabilidad en el tiempo (orden cronológico).
    // La gráfica trabaja en escala 0..1; se normaliza si los datos vienen
    // como porcentaje (0..100).
    final sorted = [...results]
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    final divisor = results.any((r) => r.probability > 1) ? 100.0 : 1.0;
    final progressPoints = sorted
        .map(
          (r) => ProgressPoint(
            date: r.timestamp,
            value: r.probability / divisor,
          ),
        )
        .toList();

    return SingleChildScrollView(
      padding: AppSpacing.screen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FadeSlideIn(
            child: Row(
              children: [
                Expanded(
                  child: StatSummaryCard(
                    icon: Icons.check_circle_rounded,
                    color: AppColors.success,
                    title: 'Actividades Completadas',
                    value: '$totalActivities',
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: StatSummaryCard(
                    icon: Icons.analytics_rounded,
                    color: AppColors.info,
                    title: 'Probabilidad Promedio',
                    value: '${averageAccuracy.toStringAsFixed(1)}%',
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: StatSummaryCard(
                    icon: Icons.timer_rounded,
                    color: AppColors.warning,
                    title: 'Tiempo Total',
                    value: '${totalTime.inMinutes} min',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xxl),
          ChartCard(
            title: 'Evolución de Resultados',
            height: 260,
            child: ProgressLineChart(
              points: progressPoints,
              lineColor: AppColors.secondary,
            ),
          ),
          const SizedBox(height: AppSpacing.xxl),
          Text('Desempeño por Actividad', style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.md),
          ActivityBreakdown(byActivity: byActivity),
        ],
      ),
    );
  }
}

// ============================================================
// HISTORIAL - Resultados ordenados por fecha
// ============================================================
class _HistoryTab extends StatelessWidget {
  final List<ActivityResult> results;

  const _HistoryTab({required this.results});

  @override
  Widget build(BuildContext context) {
    // Ordenar por fecha descendente
    final sorted = [...results]
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));

    return ListView.builder(
      padding: AppSpacing.screen,
      itemCount: sorted.length,
      itemBuilder: (context, index) {
        return FadeSlideIn.staggered(
          index: index,
          child: Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: ChildHistoryTile(result: sorted[index]),
          ),
        );
      },
    );
  }
}
