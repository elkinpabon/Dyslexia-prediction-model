import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/activity_result.dart';
import '../../../data/models/round_data.dart';
import '../../../data/services/audio/sound_effects.dart';
import '../../../data/services/api_service.dart';
import '../../../data/services/db/database_service.dart';
import '../../../data/services/db/practice_progress_service.dart';
import '../../../data/services/db/screening_progress_service.dart';
import '../../../data/services/report/screening_report_service.dart';
import '../../../data/services/screening_evaluation_service.dart';
import '../../../shared/widgets/widgets.dart';
import '../widgets/celebration_header.dart';
import '../widgets/metric_tile.dart';
import '../widgets/prediction_card.dart';
import '../widgets/rounds_breakdown_list.dart';
import '../widgets/score_ring.dart';

/// Pantalla de resultados finales de las 10 rondas de una actividad
/// o del test de cribado.
///
/// Muestra la celebración con anillo de puntuación animado, las métricas
/// agregadas, el detalle por ronda y —cuando el backend responde— la
/// evaluación del modelo de IA con su nivel de riesgo.
class RoundResultsScreen extends StatefulWidget {
  final ActivityRoundResult result;
  final String userId;
  final String childId;
  final String? practiceAttemptId;

  /// `true` solo para el test de cribado: evalúa con el modelo ML y
  /// persiste el resultado. Los juegos de práctica (false) muestran
  /// únicamente las métricas locales — el modelo se diseñó para el test
  /// completo y una sola actividad no es un cribado válido.
  final bool isScreening;

  const RoundResultsScreen({
    super.key,
    required this.result,
    required this.userId,
    required this.childId,
    this.isScreening = false,
    this.practiceAttemptId,
  });

  @override
  State<RoundResultsScreen> createState() => _RoundResultsScreenState();
}

class _RoundResultsScreenState extends State<RoundResultsScreen>
    with SlowServerHint<RoundResultsScreen> {
  /// Punto de corte para el layout de dos paneles (tablets en landscape).
  static const double _wideBreakpoint = 720;
  static const double _leftPanelWidth = 340;
  static const double _compactPanelWidth = 250;

  bool _isEvaluating = false;
  bool _practiceSaveFailed = false;
  ActivityResult? _mlResult;

  /// Mensaje de error de la evaluación (estado error con reintento).
  String? _evaluationError;

  /// Id del cribado guardado offline; se elimina al evaluar con éxito.
  String? _pendingId;

  String get _savedOfflineNote => _pendingId != null
      ? '\n\nLas respuestas quedaron guardadas en este dispositivo. '
            'Puedes reintentar aquí o volver al inicio y comprobar la conexión.'
      : '';

  @override
  void initState() {
    super.initState();
    // Solo el cribado completo se evalúa con el modelo; la práctica se
    // guarda localmente sin predicción para el historial del niño.
    if (widget.isScreening) {
      _evaluateWithML();
    } else {
      _persistPracticeResult();
      SoundEffects.play(Sfx.win);
    }
  }

  /// Guarda el resultado de un juego de práctica (solo métricas locales,
  /// nunca predicción ML) para que aparezca en las estadísticas del niño.
  Future<void> _persistPracticeResult() async {
    final attemptId = widget.practiceAttemptId;
    final practiceResult = ActivityResult(
      activityId: widget.result.activityId,
      activityName: widget.result.activityName,
      timestamp: widget.result.endTime,
      result: 'PRÁCTICA',
      probability: 0,
      confidence: 0,
      kind: ActivityResultKind.practice,
      details: {
        'averageAccuracy': widget.result.averageAccuracy,
        'totalClicks': widget.result.totalClicks,
        'totalHits': widget.result.totalHits,
        'totalMisses': widget.result.totalMisses,
        'rounds': widget.result.rounds
            .map(
              (round) => {
                'roundNumber': round.roundNumber,
                'clicks': round.clicks,
                'hits': round.hits,
                'misses': round.misses,
                'accuracy': round.accuracy,
                'avgReactionMs': round.avgReactionMs,
              },
            )
            .toList(),
      },
      duration: widget.result.totalDuration,
    );

    final saved = await DatabaseService().saveActivityResult(
      userId: widget.userId,
      childId: widget.childId,
      result: practiceResult,
      localResultId: attemptId == null ? null : 'practice_$attemptId',
    );
    if (saved && attemptId != null) {
      try {
        await const PracticeProgressService().finish(
          widget.userId,
          widget.childId,
          widget.result.activityId,
          attemptId,
        );
      } catch (_) {
        // El resultado ya está guardado; reabrir el borrador usa el mismo ID.
      }
    }
    if (mounted) setState(() => _practiceSaveFailed = !saved);
  }

  /// Envía las rondas al backend, construye el [ActivityResult] con la
  /// predicción del modelo y lo guarda en la base de datos local.
  Future<void> _evaluateWithML() async {
    if (_isEvaluating) return;
    final apiService = context.read<ApiService>();
    setState(() {
      _isEvaluating = true;
      _evaluationError = null;
    });
    watchSlowServer();

    try {
      if (_pendingId == null) {
        _pendingId = await DatabaseService().savePendingScreening(
          userId: widget.userId,
          childId: widget.childId,
          result: widget.result,
        );
        if (_pendingId == null) {
          throw const ApiException(
            'No se pudo guardar la prueba en el dispositivo. Libera espacio si es necesario y vuelve a intentarlo.',
          );
        }
        await ScreeningProgressService().clearFor(
          userId: widget.userId,
          childId: widget.childId,
        );
      }
      final evaluationService = ScreeningEvaluationService(
        apiService: apiService,
      );

      // Evalúa con la demografía real del perfil, guarda el resultado en
      // la BD local y elimina el registro pendiente si todo tiene éxito.
      final mlResult = await evaluationService.evaluateAndSave(
        userId: widget.userId,
        childId: widget.childId,
        result: widget.result,
        pendingId: _pendingId,
      );
      _pendingId = null;

      if (mounted) {
        setState(() => _mlResult = mlResult);
        // No se lee ningún mensaje por voz: los resultados se muestran
        // visualmente para que la familia los revise con calma.
      }
    } on ApiException catch (e) {
      // Error con mensaje del servidor (validación, modelo caído, red).
      debugPrint('Error de API en evaluación ML: $e');
      if (mounted) {
        setState(() => _evaluationError = '${e.message}$_savedOfflineNote');
      }
    } catch (e) {
      debugPrint('Error en evaluación ML: $e');
      if (mounted) {
        setState(
          () => _evaluationError =
              'No se pudieron preparar los resultados. Inténtalo de nuevo.'
              '$_savedOfflineNote',
        );
      }
    } finally {
      stopWatchingSlowServer();
      if (mounted) {
        setState(() => _isEvaluating = false);
      }
    }
  }

  /// Genera y comparte el informe PDF del cribado (para el especialista).
  Future<void> _shareReport() async {
    final mlResult = _mlResult;
    if (mlResult == null) return;
    try {
      final db = DatabaseService();
      final child = await db.getChildById(widget.childId);
      if (child == null) {
        throw Exception('No se encontró el perfil del niño');
      }
      final tutor = await db.getUserById(child.tutorId);

      await ScreeningReportService().shareReport(
        result: mlResult,
        child: child,
        tutorName: tutor?.name,
      );
    } catch (e) {
      debugPrint('Error generando informe PDF: $e');
      if (mounted) {
        AppSnackbar.error(context, 'No se pudo generar el informe PDF');
      }
    }
  }

  String _formatDuration(Duration duration) {
    final mins = duration.inMinutes;
    final secs = duration.inSeconds % 60;
    return '${mins}m ${secs}s';
  }

  @override
  Widget build(BuildContext context) {
    final content = _buildContent();
    return AppScaffold(
      // Fondo y confeti solo en los juegos: el cribado termina sobrio.
      background: widget.isScreening ? null : const KidsBackdrop(),
      body: LoadingOverlay(
        isLoading: _isEvaluating,
        message: serverIsSlow
            ? SlowServerHint.message
            : 'Preparando el resultado...',
        child: widget.isScreening
            ? content
            : Stack(
                children: [
                  content,
                  const Positioned.fill(child: ConfettiBurst()),
                ],
              ),
      ),
    );
  }

  Widget _buildContent() {
    return Column(
      children: [
        // En celular la cabecera y los botones pasan al panel izquierdo
        // para dejar el alto a la conclusión.
        if (!context.isCompactLandscape)
          ScreenHeader(
            title: widget.isScreening
                ? 'Resultados finales'
                : '¡Juego terminado!',
            subtitle:
                '${widget.result.rounds.length} '
                '${widget.isScreening ? 'tareas' : 'rondas'} completadas',
          ),
        if (_practiceSaveFailed)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxl),
            child: StatusBanner(
              type: StatusBannerType.error,
              message: 'El resultado de práctica no se guardó en el historial.',
              trailing: IconButton(
                tooltip: 'Reintentar guardado',
                onPressed: () {
                  setState(() => _practiceSaveFailed = false);
                  _persistPracticeResult();
                },
                icon: const Icon(Icons.refresh_rounded),
              ),
            ),
          ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= _wideBreakpoint;
              return isWide ? _buildWideLayout() : _buildNarrowLayout();
            },
          ),
        ),
        if (!context.isCompactLandscape)
          _BottomActions(onBack: _goBack, onHome: _goHome),
      ],
    );
  }

  void _goBack() => Navigator.pop(context);

  void _goHome() => Navigator.of(context).popUntil((route) => route.isFirst);

  /// Landscape: dos paneles — izquierda celebración + anillo,
  /// derecha métricas/detalle/predicción con scroll.
  Widget _buildWideLayout() {
    final compact = context.isCompactLandscape;
    final celebration = SingleChildScrollView(
      padding: compact
          ? const EdgeInsets.all(AppSpacing.md)
          : AppSpacing.screen,
      child: FadeSlideIn(
        child: _CelebrationPanel(
          result: widget.result,
          celebrate: !widget.isScreening,
          compact: compact,
        ),
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: compact ? _compactPanelWidth : _leftPanelWidth,
          child: !compact
              ? celebration
              : Column(
                  children: [
                    Expanded(child: Center(child: celebration)),
                    _CompactActions(onBack: _goBack, onHome: _goHome),
                  ],
                ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: AppSpacing.screen,
            child: _DetailsColumn(
              result: widget.result,
              mlResult: _mlResult,
              isScreening: widget.isScreening,
              evaluationError: _evaluationError,
              onRetry: _evaluateWithML,
              onShareReport: _shareReport,
              formatDuration: _formatDuration,
            ),
          ),
        ),
      ],
    );
  }

  /// Portrait / pantallas estrechas: una sola columna con scroll.
  Widget _buildNarrowLayout() {
    return SingleChildScrollView(
      padding: AppSpacing.screen,
      child: Column(
        children: [
          FadeSlideIn(
            child: _CelebrationPanel(
              result: widget.result,
              celebrate: !widget.isScreening,
            ),
          ),
          const SizedBox(height: AppSpacing.xxl),
          _DetailsColumn(
            result: widget.result,
            mlResult: _mlResult,
            isScreening: widget.isScreening,
            evaluationError: _evaluationError,
            onRetry: _evaluateWithML,
            onShareReport: _shareReport,
            formatDuration: _formatDuration,
          ),
        ],
      ),
    );
  }
}

/// Panel izquierdo: cabecera y puntuación. Los juegos premian con
/// estrellas; el cribado muestra el anillo de precisión, sin premio.
class _CelebrationPanel extends StatelessWidget {
  final ActivityRoundResult result;
  final bool celebrate;
  final bool compact;

  const _CelebrationPanel({
    required this.result,
    required this.celebrate,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        CelebrationHeader(
          activityName: result.activityName,
          roundsCompleted: result.rounds.length,
          celebrate: celebrate,
          compact: compact,
        ),
        SizedBox(height: compact ? AppSpacing.md : AppSpacing.xxl),
        if (celebrate)
          _StarPrize(accuracy: result.averageAccuracy, compact: compact)
        else
          ScoreRing(value: result.averageAccuracy, size: compact ? 112 : 200),
      ],
    );
  }
}

/// Premio de un juego: de una a tres estrellas y una frase de ánimo. La
/// precisión queda debajo, en pequeño, para el adulto.
class _StarPrize extends StatelessWidget {
  final double accuracy;
  final bool compact;

  const _StarPrize({required this.accuracy, required this.compact});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stars = StarRating.forAccuracy(accuracy);
    final percent = (accuracy.clamp(0.0, 1.0) * 100).round();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        StarRating(stars: stars, size: compact ? 40 : 68),
        SizedBox(height: compact ? AppSpacing.xs : AppSpacing.md),
        Text(
          switch (stars) {
            3 => '¡Increíble!',
            2 => '¡Muy buen trabajo!',
            _ => '¡Buen esfuerzo! Sigue practicando',
          },
          style:
              (compact
                      ? theme.textTheme.titleSmall
                      : theme.textTheme.titleLarge)
                  ?.copyWith(fontWeight: FontWeight.w800),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Precisión: $percent %',
          style: theme.textTheme.bodySmall?.copyWith(
            color: context.colors.textSecondary,
          ),
        ),
      ],
    );
  }
}

/// Salidas de la pantalla en celular: caben bajo el panel izquierdo.
class _CompactActions extends StatelessWidget {
  final VoidCallback onBack;
  final VoidCallback onHome;

  const _CompactActions({required this.onBack, required this.onHome});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: 'Volver',
            child: TapScale(
              onTap: onBack,
              child: Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: AppRadius.mdAll,
                  border: Border.all(color: colors.border),
                ),
                child: Icon(
                  Icons.arrow_back_rounded,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: AppButton.primary(
              label: 'Inicio',
              icon: Icons.home_rounded,
              expanded: true,
              onPressed: onHome,
            ),
          ),
        ],
      ),
    );
  }
}

/// Columna derecha: conclusión del cribado, métricas y detalle de tareas.
class _DetailsColumn extends StatelessWidget {
  final ActivityRoundResult result;
  final ActivityResult? mlResult;
  final bool isScreening;
  final String? evaluationError;
  final VoidCallback onRetry;
  final VoidCallback onShareReport;
  final String Function(Duration) formatDuration;

  const _DetailsColumn({
    required this.result,
    required this.mlResult,
    required this.isScreening,
    required this.evaluationError,
    required this.onRetry,
    required this.onShareReport,
    required this.formatDuration,
  });

  @override
  Widget build(BuildContext context) {
    // En el cribado lo primero es la conclusión; las métricas van después.
    final outcome = <Widget>[
      if (mlResult != null) ...[
        FadeSlideIn.staggered(
          index: 0,
          child: PredictionCard(result: mlResult!),
        ),
        const SizedBox(height: AppSpacing.lg),
        FadeSlideIn.staggered(
          index: 1,
          child: AppButton.outline(
            label: 'Compartir informe (PDF)',
            icon: Icons.picture_as_pdf_rounded,
            expanded: true,
            onPressed: onShareReport,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
      ] else if (evaluationError != null) ...[
        FadeSlideIn.staggered(
          index: 0,
          child: _EvaluationErrorCard(
            message: evaluationError!,
            onRetry: onRetry,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
      ],
    ];

    Widget pair(int index, MetricTile left, MetricTile right) =>
        FadeSlideIn.staggered(
          index: index,
          child: Row(
            children: [
              Expanded(child: left),
              const SizedBox(width: AppSpacing.lg),
              Expanded(child: right),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isScreening) ...outcome,
        pair(
          2,
          MetricTile(
            label: 'Tiempo total',
            value: formatDuration(result.totalDuration),
            icon: Icons.timer_rounded,
            color: AppColors.info,
          ),
          MetricTile(
            label: 'Total de toques',
            value: '${result.totalClicks}',
            icon: Icons.touch_app_rounded,
            color: AppColors.activityVisual,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        pair(
          3,
          MetricTile(
            label: 'Aciertos',
            value: '${result.totalHits}',
            icon: Icons.check_circle_rounded,
            color: AppColors.success,
          ),
          MetricTile(
            label: 'Fallos',
            value: '${result.totalMisses}',
            icon: Icons.cancel_rounded,
            color: AppColors.error,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        FadeSlideIn.staggered(
          index: 4,
          child: RoundsBreakdownList(
            rounds: result.rounds,
            collapsible: isScreening,
          ),
        ),
        if (!isScreening) ...[
          const SizedBox(height: AppSpacing.lg),
          FadeSlideIn.staggered(index: 5, child: const _PracticeModeBanner()),
        ],
      ],
    );
  }
}

/// Banner informativo del modo práctica: los juegos sueltos no generan
/// predicción (el modelo de cribado se diseñó para el test completo).
class _PracticeModeBanner extends StatelessWidget {
  const _PracticeModeBanner();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
              size: 24,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Modo práctica', style: theme.textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Los juegos de práctica no generan predicción de dislexia. '
                  'Para una evaluación con IA, realiza la prueba de cribado '
                  'completa desde el inicio.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: context.colors.textSecondary,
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

/// Estado de error de la evaluación con IA, con reintento.
///
/// Las métricas locales de la actividad siguen visibles: solo falla la
/// predicción remota.
class _EvaluationErrorCard extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _EvaluationErrorCard({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.cloud_off_rounded,
                  color: AppColors.error,
                  size: 24,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  'No se pudo evaluar con IA',
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            message,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: context.colors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppButton.outline(
            label: 'Reintentar evaluación',
            icon: Icons.refresh_rounded,
            expanded: true,
            onPressed: onRetry,
          ),
        ],
      ),
    );
  }
}

/// Botones grandes de salida: volver a la pantalla anterior o al inicio.
class _BottomActions extends StatelessWidget {
  final VoidCallback onBack;
  final VoidCallback onHome;

  const _BottomActions({required this.onBack, required this.onHome});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xxl,
        AppSpacing.md,
        AppSpacing.xxl,
        AppSpacing.lg,
      ),
      child: Row(
        children: [
          Expanded(
            child: AppButton.outline(
              label: 'Volver',
              icon: Icons.arrow_back_rounded,
              size: AppButtonSize.large,
              expanded: true,
              onPressed: onBack,
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: AppButton.primary(
              label: 'Volver al inicio',
              icon: Icons.home_rounded,
              size: AppButtonSize.large,
              expanded: true,
              onPressed: onHome,
            ),
          ),
        ],
      ),
    );
  }
}
