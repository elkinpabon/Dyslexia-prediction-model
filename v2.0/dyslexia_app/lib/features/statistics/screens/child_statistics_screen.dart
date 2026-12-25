import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/activity_result.dart';
import '../../../data/models/child_profile.dart';
import '../../../data/services/db/database_service.dart';
import '../../../data/services/report/screening_report_service.dart';
import '../../../shared/widgets/widgets.dart';
import '../widgets/accuracy_chart.dart';
import '../widgets/activity_breakdown.dart';
import '../widgets/chart_card.dart';
import '../widgets/history_list.dart';
import '../widgets/stat_summary_card.dart';

/// Pantalla de Estadísticas del Niño.
///
/// Separa explícitamente los dos tipos de resultado:
/// - Cribado (con predicción del modelo ML): Resumen + Historial.
/// - Práctica (juegos, solo métricas locales): pestaña propia, sin
///   probabilidades ni niveles de riesgo.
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
  static const int _tabCount = 3;

  late TabController _tabController;
  late DatabaseService _dbService;
  List<ActivityResult> _screenings = [];
  List<ActivityResult> _practices = [];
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
      final results = await _dbService.getChildActivityResults(widget.childId);

      if (!mounted) return;
      setState(() {
        _screenings = results.where((r) => !r.isPractice).toList();
        _practices = results.where((r) => r.isPractice).toList();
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
        title: Text(
          'Estadísticas de ${widget.child.name}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(68),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xxl,
                  0,
                  AppSpacing.xxl,
                  AppSpacing.md,
                ),
                child: KidsTabBar(
                  controller: _tabController,
                  tabs: const [
                    KidsTabItem(
                      label: 'Resumen',
                      icon: Icons.dashboard_rounded,
                    ),
                    KidsTabItem(
                      label: 'Historial',
                      icon: Icons.history_rounded,
                    ),
                    KidsTabItem(
                      label: 'Práctica',
                      icon: Icons.sports_esports_rounded,
                    ),
                  ],
                ),
              ),
            ),
          ),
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
    if (_screenings.isEmpty && _practices.isEmpty) {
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
        ScreeningSummaryTab(results: _screenings),
        _HistoryTab(results: _screenings, onShare: _shareReport),
        _PracticeTab(results: _practices),
      ],
    );
  }

  /// Genera el informe PDF de un cribado del historial y lo comparte.
  Future<void> _shareReport(ActivityResult result) async {
    try {
      final tutor = await _dbService.getUserById(widget.child.tutorId);
      await ScreeningReportService().shareReport(
        result: result,
        child: widget.child,
        tutorName: tutor?.name,
      );
    } catch (e) {
      debugPrint('Error generando informe PDF: $e');
      if (mounted) {
        AppSnackbar.error(context, 'No se pudo generar el informe PDF');
      }
    }
  }
}

/// Advertencia clínica: obligatoria en toda vista que muestre la
/// predicción del modelo, no solo en la pantalla de resultados.
class _ClinicalDisclaimer extends StatelessWidget {
  const _ClinicalDisclaimer();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.info.withValues(alpha: 0.14),
            AppColors.sky.withValues(alpha: 0.08),
          ],
        ),
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.info.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppColors.info.withValues(alpha: 0.18),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.info_outline_rounded,
              color: AppColors.info,
              size: 20,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              'Los resultados del modelo son un cribado orientativo, '
              'NO un diagnóstico. Ante cualquier duda, consulta con un '
              'especialista.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: context.colors.textSecondary,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// RESUMEN - KPIs, evolución y desglose por actividad (solo cribado)
// ============================================================
class ScreeningSummaryTab extends StatelessWidget {
  final List<ActivityResult> results;

  const ScreeningSummaryTab({super.key, required this.results});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (results.isEmpty) {
      return const EmptyState(
        icon: Icons.assignment_turned_in_rounded,
        title: 'Aún no hay pruebas de cribado',
        message:
            'Completa la prueba de cribado para ver la evaluación '
            'del modelo aquí.',
      );
    }

    final totalActivities = results.length;
    // Una prueba no concluyente no estima nada: su probabilidad no entra en
    // el promedio ni en la gráfica, y se avisa de que existe.
    final conclusive = results.where((r) => !r.isInconclusive).toList();
    final inconclusiveCount = totalActivities - conclusive.length;
    final averageProbability = conclusive.isEmpty
        ? null
        : conclusive.fold<double>(0, (sum, r) => sum + r.probability) /
              conclusive.length;
    final totalTime = results.fold<Duration>(
      Duration.zero,
      (sum, r) => sum + r.duration,
    );

    // Agrupar por actividad
    final byActivity = <String, List<ActivityResult>>{};
    for (final result in conclusive) {
      (byActivity[result.activityId] ??= []).add(result);
    }

    // Evolución de la probabilidad en el tiempo (orden cronológico).
    // La gráfica trabaja en escala 0..1; se normaliza si los datos vienen
    // como porcentaje (0..100).
    final sorted = [...conclusive]
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    final divisor = conclusive.any((r) => r.probability > 1) ? 100.0 : 1.0;
    final progressPoints = sorted
        .map(
          (r) =>
              ProgressPoint(date: r.timestamp, value: r.probability / divisor),
        )
        .toList();

    return SingleChildScrollView(
      padding: AppSpacing.screen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FadeSlideIn(child: _ClinicalDisclaimer()),
          const SizedBox(height: AppSpacing.lg),
          if (inconclusiveCount > 0) ...[
            StatusBanner(
              type: StatusBannerType.info,
              message: conclusive.isEmpty
                  ? (totalActivities == 1
                        ? 'La prueba fue no concluyente: con esas respuestas '
                              'no se pudo estimar el riesgo. Se sugiere '
                              'repetirla con acompañamiento.'
                        : 'Las $totalActivities pruebas fueron no '
                              'concluyentes: con esas respuestas no se pudo '
                              'estimar el riesgo. Se sugiere repetirla con '
                              'acompañamiento.')
                  : '$inconclusiveCount de $totalActivities pruebas '
                        '${inconclusiveCount == 1 ? 'fue no concluyente y no cuenta' : 'fueron no concluyentes y no cuentan'} '
                        'en el promedio ni en la gráfica.',
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
          FadeSlideIn.staggered(
            index: 1,
            child: Row(
              children: [
                Expanded(
                  child: StatSummaryCard(
                    icon: Icons.assignment_turned_in_rounded,
                    color: AppColors.primary,
                    title: 'Pruebas de cribado',
                    value: '$totalActivities',
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: StatSummaryCard(
                    icon: Icons.analytics_rounded,
                    color: AppColors.info,
                    title: 'Probabilidad Promedio',
                    value: averageProbability == null
                        ? 'Sin dato'
                        : '${averageProbability.toStringAsFixed(1)}%',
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
          if (conclusive.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xxl),
            ChartCard(
              title: 'Evolución de la probabilidad estimada',
              height: 260,
              child: ProgressLineChart(
                points: progressPoints,
                lineColor: AppColors.secondary,
              ),
            ),
            const SizedBox(height: AppSpacing.xxl),
            Text(
              'Probabilidad promedio por prueba',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.md),
            ActivityBreakdown(byActivity: byActivity),
          ],
        ],
      ),
    );
  }
}

// ============================================================
// HISTORIAL - Cribados ordenados por fecha
// ============================================================
class _HistoryTab extends StatelessWidget {
  final List<ActivityResult> results;
  final void Function(ActivityResult result) onShare;

  const _HistoryTab({required this.results, required this.onShare});

  @override
  Widget build(BuildContext context) {
    if (results.isEmpty) {
      return const EmptyState(
        icon: Icons.history_rounded,
        title: 'Sin pruebas de cribado',
        message: 'El historial de evaluaciones aparecerá aquí.',
      );
    }

    // Ordenar por fecha descendente
    final sorted = [...results]
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));

    return ListView.builder(
      padding: AppSpacing.screen,
      itemCount: sorted.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return const Padding(
            padding: EdgeInsets.only(bottom: AppSpacing.lg),
            child: _ClinicalDisclaimer(),
          );
        }
        final result = sorted[index - 1];
        return FadeSlideIn.staggered(
          index: index - 1,
          child: Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: ChildHistoryTile(
              result: result,
              onShare: () => onShare(result),
            ),
          ),
        );
      },
    );
  }
}

// ============================================================
// PRÁCTICA - Juegos educativos (sin predicción del modelo)
// ============================================================
class _PracticeTab extends StatelessWidget {
  final List<ActivityResult> results;

  const _PracticeTab({required this.results});

  @override
  Widget build(BuildContext context) {
    if (results.isEmpty) {
      return const EmptyState(
        icon: Icons.sports_esports_rounded,
        title: 'Aún no hay juegos de práctica',
        message:
            'Las sesiones de los juegos educativos aparecerán aquí. '
            'La práctica no genera predicción del modelo.',
      );
    }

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
            child: _PracticeTile(result: sorted[index]),
          ),
        );
      },
    );
  }
}

/// Sesión de práctica: nombre del juego, fecha y precisión local.
class _PracticeTile extends StatelessWidget {
  final ActivityResult result;

  const _PracticeTile({required this.result});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;

    final accuracyRaw = result.details['averageAccuracy'];
    final accuracy = accuracyRaw is num
        ? (accuracyRaw * 100).clamp(0, 100)
        : null;
    final date = result.timestamp;

    return AppCard(
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.info.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.sports_esports_rounded,
              color: AppColors.info,
              size: 22,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(result.activityName, style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(
                  '${date.day}/${date.month}/${date.year} · '
                  '${result.duration.inMinutes} min',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (accuracy != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${accuracy.toStringAsFixed(0)}%',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: AppColors.success,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'precisión',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
