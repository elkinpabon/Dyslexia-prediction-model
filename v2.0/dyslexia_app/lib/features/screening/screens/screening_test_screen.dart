import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/round_data.dart';
import '../../../data/services/audio/audio_service.dart';
import '../../../data/services/db/screening_progress_service.dart';
import '../../../shared/widgets/widgets.dart';
import '../../results/screens/round_results_screen.dart';
import '../../activities/shared/activity_progress_scope.dart';
import '../../../data/models/screening_progress.dart';
import '../controllers/screening_test_controller.dart';
import '../models/lumi_script.dart';
import '../models/screening_phase.dart';
import '../widgets/lumi_page.dart';
import '../widgets/screening_modals.dart';
import '../widgets/screening_stage.dart';

/// Test de cribado: pantalla delgada de composición.
///
/// Toda la lógica vive en [ScreeningTestController] y lo que se ve durante
/// una tarea en [ScreeningStage]; aquí solo queda el wiring de
/// modales/navegación.
class ScreeningTestScreen extends StatefulWidget {
  final String userId;
  final String childId;
  final bool resumeSaved;

  const ScreeningTestScreen({
    super.key,
    required this.userId,
    required this.childId,
    this.resumeSaved = false,
  });

  @override
  State<ScreeningTestScreen> createState() => _ScreeningTestScreenState();
}

class _ScreeningTestScreenState extends State<ScreeningTestScreen> {
  final _progressService = ScreeningProgressService();
  ScreeningTestController? _controller;
  bool _showingExitDialog = false;

  @override
  void initState() {
    super.initState();
    // La inicialización es asíncrona: primero se comprueba si hay un
    // test interrumpido reanudable para este niño.
    WidgetsBinding.instance.addPostFrameCallback((_) => _initTest());
  }

  Future<void> _initTest() async {
    if (!mounted) return;
    final assigned = ActivityProgressScope.of(context);
    if (assigned != null) {
      _startController(
        ScreeningProgress(
          userId: widget.userId,
          childId: widget.childId,
          nextTask: assigned.rounds.length,
          rounds: assigned.rounds,
          elapsedSeconds: assigned.elapsedSeconds,
          savedAt: DateTime.now(),
        ),
        (progress) =>
            assigned.onProgress(progress.rounds, progress.elapsedSeconds),
      );
      return;
    }
    var resume = await _progressService.loadFor(
      userId: widget.userId,
      childId: widget.childId,
    );
    if (!mounted) return;
    if (resume == null && widget.resumeSaved) {
      AppSnackbar.warning(context, 'Ese avance ya no está disponible.');
      Navigator.of(context).pop();
      return;
    }

    if (resume != null && !widget.resumeSaved) {
      final continueTest = await ScreeningModals.confirmResume(
        context,
        completedTasks: resume.rounds.length,
        totalTasks: ScreeningTestController.totalTasks,
      );
      if (!mounted) return;
      if (continueTest == null) {
        Navigator.of(context).pop();
        return;
      }
      if (!continueTest) {
        await _progressService.clearFor(
          userId: widget.userId,
          childId: widget.childId,
        );
        resume = null;
      }
    }
    if (!mounted) return;
    if (resume == null) {
      await _progressService.save(
        ScreeningProgress(
          userId: widget.userId,
          childId: widget.childId,
          nextTask: 0,
          rounds: const [],
          elapsedSeconds: 0,
          savedAt: DateTime.now(),
        ),
      );
    }
    if (!mounted) return;
    _startController(resume, _progressService.save);
  }

  void _startController(
    ScreeningProgress? resume,
    void Function(ScreeningProgress) onProgress,
  ) {
    final controller =
        ScreeningTestController(
            userId: widget.userId,
            childId: widget.childId,
            resumeFrom: resume,
          )
          ..onShowPhaseIntro = _showPhaseIntro
          ..onFinished = _goToResults
          ..onProgressChanged = onProgress;

    setState(() => _controller = controller);
    controller.start();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _showPhaseIntro(
    int activityNumber,
    ScreeningPhaseConfig phase,
    bool isFirstOfType,
  ) async {
    final controller = _controller;
    if (!mounted || controller == null) return;
    // Mientras Lumi explica, se descargan sus frases de esta parada.
    for (final phrase in LumiScript.prompts(phase.phase)) {
      unawaited(AudioService().prepare(phrase));
    }
    final journey = controller.journey;
    final stop = journey.indexWhere((stop) => stop.phase == phase) + 1;
    final start = await Navigator.of(context).push<bool>(
      PageRouteBuilder(
        transitionDuration: AppMotion.slow,
        transitionsBuilder: (_, animation, __, child) =>
            FadeTransition(opacity: animation, child: child),
        pageBuilder: (page, _, __) => PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _leaveFrom(page);
          },
          child: LumiPage(
            accent: phase.accent,
            top: ScreeningTopBar(
              onBack: () => _leaveFrom(page),
              journey: journey,
              current: phase,
            ),
            overline:
                'Parada $stop de ${journey.length}  ·  '
                'Tarea ${activityNumber + 1} de ${ScreeningPhases.totalTasks}',
            icon: phase.icon,
            title: phase.introTitle,
            speech: phase.introVoice,
            actionLabel: isFirstOfType ? '¡A jugar!' : 'Continuar',
            onAction: () => Navigator.of(page).pop(true),
          ),
        ),
      ),
    );
    if (start == true) return;
    // Salió de la prueba: la tarea no debe llegar a empezar.
    if (mounted) Navigator.of(context).pop();
    await Completer<void>().future;
  }

  Future<void> _leaveFrom(BuildContext page) async {
    if (_showingExitDialog) return;
    _showingExitDialog = true;
    final leave = await ScreeningModals.confirmExit(page);
    _showingExitDialog = false;
    if (leave && page.mounted) Navigator.of(page).pop(false);
  }

  void _goToResults(ActivityRoundResult result) {
    if (!mounted) return;
    final assigned = ActivityProgressScope.of(context);
    if (assigned != null) {
      assigned.onFinish(result);
      return;
    }
    context.replaceScreen(
      RoundResultsScreen(
        result: result.inTaskOrder(),
        userId: widget.userId,
        childId: widget.childId,
        // Solo el test completo genera predicción del modelo ML.
        isScreening: true,
      ),
    );
  }

  Future<void> _confirmExit() async {
    if (_showingExitDialog) return;
    _showingExitDialog = true;
    try {
      final shouldExit = await ScreeningModals.confirmExit(context);
      if (shouldExit && mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      _showingExitDialog = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) {
      // Comprobando si hay un test reanudable (diálogo incluido).
      return const AppScaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmExit();
      },
      child: Scaffold(
        body: ScreeningStage(controller: controller, onBack: _confirmExit),
      ),
    );
  }
}
