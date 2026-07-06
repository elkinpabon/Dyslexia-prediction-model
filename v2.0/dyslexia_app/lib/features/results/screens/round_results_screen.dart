import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/activity_result.dart';
import '../../../data/models/round_data.dart';
import '../../../data/services/api_service.dart';
import '../../../data/services/db/database_service.dart';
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

  const RoundResultsScreen({
    super.key,
    required this.result,
    required this.userId,
    required this.childId,
  });

  @override
  State<RoundResultsScreen> createState() => _RoundResultsScreenState();
}

class _RoundResultsScreenState extends State<RoundResultsScreen> {
  /// Punto de corte para el layout de dos paneles (tablets en landscape).
  static const double _wideBreakpoint = 720;
  static const double _leftPanelWidth = 340;

  bool _isEvaluating = false;
  ActivityResult? _mlResult;

  /// Mensaje de error de la evaluación (estado error con reintento).
  String? _evaluationError;

  @override
  void initState() {
    super.initState();
    _evaluateWithML();
  }

  /// Envía las rondas al backend, construye el [ActivityResult] con la
  /// predicción del modelo y lo guarda en la base de datos local.
  Future<void> _evaluateWithML() async {
    setState(() {
      _isEvaluating = true;
      _evaluationError = null;
    });

    try {
      final apiService = context.read<ApiService>();
      final dbService = DatabaseService();

      if (widget.result.childId == null) {
        throw Exception('El resultado no tiene un ID de niño asociado');
      }

      final child = await dbService.getChildById(widget.result.childId!);
      if (child == null) {
        throw Exception('No se encontró el perfil del niño');
      }

      // Información del padre/tutor.
      final tutor = await dbService.getUserById(child.tutorId);
      final tutorName = tutor?.name ?? 'Usuario Desconocido';

      // Datos del niño para el backend.
      final userData = {
        'gender': 'Male',
        'age': child.age,
        'native_lang': true,
        'other_lang': false,
      };

      // Evaluación con el modelo ML usando IDs reales de la BD local.
      final response = await apiService.evaluateAllActivities(
        userData: userData,
        completedActivities: [widget.result],
        userId: child.tutorId,
        childId: child.id,
        userName: tutorName,
        childName: child.name,
      );

      if (mounted) {
        // El backend ya envía probability/confidence en porcentaje (0-100).
        final mlResult = ActivityResult(
          activityId: widget.result.activityId,
          activityName: widget.result.activityName,
          timestamp: DateTime.now(),
          result: response['result'],
          probability: (response['probability'] as num).toDouble(),
          confidence: (response['confidence'] as num).toDouble(),
          details: {
            'risk_level': response['risk_level'],
            'recommendation': response['recommendation'],
            'model_version': response['model']?['version'],
            'activities_processed': response['details']
                ['activities_processed'],
            'total_rounds': response['details']['total_rounds'],
            'global_accuracy': response['details']['global_accuracy'],
            'rounds': widget.result.rounds
                .map(
                  (round) => {
                    'roundNumber': round.roundNumber,
                    'clicks': round.clicks,
                    'hits': round.hits,
                    'misses': round.misses,
                    'score': round.score,
                    'accuracy': round.accuracy,
                    'missrate': round.missrate,
                  },
                )
                .toList(),
            'totalClicks': widget.result.totalClicks,
            'totalHits': widget.result.totalHits,
            'totalMisses': widget.result.totalMisses,
            'averageAccuracy': widget.result.averageAccuracy,
          },
          duration: widget.result.totalDuration,
        );

        setState(() => _mlResult = mlResult);

        // Guardar resultado CON evaluación ML.
        try {
          final db = DatabaseService();
          final saved = await db.saveActivityResult(
            userId: widget.userId,
            childId: widget.childId,
            result: mlResult,
          );

          if (saved) {
            debugPrint(
              'Resultado guardado exitosamente con ML - '
              'userId: ${widget.userId}, childId: ${widget.childId}',
            );
          } else {
            debugPrint('Error: No se pudo guardar el resultado');
            if (mounted) {
              AppSnackbar.warning(context, 'Error al guardar el resultado');
            }
          }
        } catch (saveError) {
          debugPrint('Error al guardar: $saveError');
          if (mounted) {
            AppSnackbar.error(context, 'Error al guardar: $saveError');
          }
        }
        // No se lee ningún mensaje por voz: los resultados se muestran
        // visualmente para que la familia los revise con calma.
      }
    } on ApiException catch (e) {
      // Error con mensaje del servidor (validación, modelo caído, red).
      debugPrint('Error de API en evaluación ML: $e');
      if (mounted) {
        setState(() => _evaluationError = e.message);
      }
    } catch (e) {
      debugPrint('Error en evaluación ML: $e');
      if (mounted) {
        setState(
          () => _evaluationError =
              'Ocurrió un error al evaluar los resultados: $e',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isEvaluating = false);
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
    return AppScaffold(
      body: LoadingOverlay(
        isLoading: _isEvaluating,
        message: 'Evaluando con IA...',
        child: Column(
          children: [
            ScreenHeader(
              title: 'Resultados finales',
              subtitle: '${widget.result.rounds.length} tareas completadas',
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth >= _wideBreakpoint;
                  return isWide ? _buildWideLayout() : _buildNarrowLayout();
                },
              ),
            ),
            _BottomActions(
              onBack: () => Navigator.pop(context),
              onHome: () =>
                  Navigator.of(context).popUntil((route) => route.isFirst),
            ),
          ],
        ),
      ),
    );
  }

  /// Landscape: dos paneles — izquierda celebración + anillo,
  /// derecha métricas/detalle/predicción con scroll.
  Widget _buildWideLayout() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: _leftPanelWidth,
          child: SingleChildScrollView(
            padding: AppSpacing.screen,
            child: FadeSlideIn(child: _CelebrationPanel(result: widget.result)),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: AppSpacing.screen,
            child: _DetailsColumn(
              result: widget.result,
              mlResult: _mlResult,
              evaluationError: _evaluationError,
              onRetry: _evaluateWithML,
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
          FadeSlideIn(child: _CelebrationPanel(result: widget.result)),
          const SizedBox(height: AppSpacing.xxl),
          _DetailsColumn(
            result: widget.result,
            mlResult: _mlResult,
            evaluationError: _evaluationError,
            onRetry: _evaluateWithML,
            formatDuration: _formatDuration,
          ),
        ],
      ),
    );
  }
}

/// Panel izquierdo: cabecera celebratoria + anillo de puntuación.
class _CelebrationPanel extends StatelessWidget {
  final ActivityRoundResult result;

  const _CelebrationPanel({required this.result});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        CelebrationHeader(
          activityName: result.activityName,
          roundsCompleted: result.rounds.length,
        ),
        const SizedBox(height: AppSpacing.xxl),
        ScoreRing(value: result.averageAccuracy),
      ],
    );
  }
}

/// Columna derecha: métricas en grid, detalle de rondas y predicción.
class _DetailsColumn extends StatelessWidget {
  final ActivityRoundResult result;
  final ActivityResult? mlResult;
  final String? evaluationError;
  final VoidCallback onRetry;
  final String Function(Duration) formatDuration;

  const _DetailsColumn({
    required this.result,
    required this.mlResult,
    required this.evaluationError,
    required this.onRetry,
    required this.formatDuration,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FadeSlideIn.staggered(
          index: 0,
          child: Row(
            children: [
              Expanded(
                child: MetricTile(
                  label: 'Tiempo total',
                  value: formatDuration(result.totalDuration),
                  icon: Icons.timer_rounded,
                  color: AppColors.info,
                ),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: MetricTile(
                  label: 'Total clicks',
                  value: '${result.totalClicks}',
                  icon: Icons.touch_app_rounded,
                  color: AppColors.activityVisual,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        FadeSlideIn.staggered(
          index: 1,
          child: Row(
            children: [
              Expanded(
                child: MetricTile(
                  label: 'Aciertos',
                  value: '${result.totalHits}',
                  icon: Icons.check_circle_rounded,
                  color: AppColors.success,
                ),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: MetricTile(
                  label: 'Fallos',
                  value: '${result.totalMisses}',
                  icon: Icons.cancel_rounded,
                  color: AppColors.error,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        FadeSlideIn.staggered(
          index: 2,
          child: RoundsBreakdownList(rounds: result.rounds),
        ),
        if (mlResult != null) ...[
          const SizedBox(height: AppSpacing.lg),
          FadeSlideIn.staggered(
            index: 3,
            child: PredictionCard(result: mlResult!),
          ),
        ] else if (evaluationError != null) ...[
          const SizedBox(height: AppSpacing.lg),
          FadeSlideIn.staggered(
            index: 3,
            child: _EvaluationErrorCard(
              message: evaluationError!,
              onRetry: onRetry,
            ),
          ),
        ],
      ],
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
