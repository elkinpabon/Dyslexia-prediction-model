import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/round_data.dart';
import '../../../data/services/audio/audio_service.dart';
import '../../../shared/widgets/widgets.dart';
import '../../results/screens/round_results_screen.dart';
import '../shared/activity_shell.dart';
import '../shared/feedback_hold.dart';
import '../shared/game_instructions_dialog.dart';
import '../shared/activity_progress_scope.dart';
import 'logic/memory_round_generator.dart';
import 'widgets/memory_element_grid.dart';
import 'widgets/memory_phase_banner.dart';
import 'widgets/memory_slot_row.dart';
import 'widgets/sequence_reveal_card.dart';

/// Actividad 3: Memoria Secuencial (PLOS ONE - Dyspector)
/// Memorizar y reproducir secuencias de letras/números.
/// Detecta dificultades de memoria de trabajo y orden secuencial.
/// 10 rondas con longitud progresiva (3→8 elementos).
/// Genera: clicks, hits, misses, score, accuracy, missrate para dataset.
class MemoryRoundsActivityScreen extends StatefulWidget {
  final String userId;
  final String childId;

  const MemoryRoundsActivityScreen({
    super.key,
    required this.userId,
    required this.childId,
  });

  @override
  State<MemoryRoundsActivityScreen> createState() =>
      _MemoryRoundsActivityScreenState();
}

/// Fases visuales de una ronda de memoria.
enum _MemoryPhase { preparing, showing, input, feedback }

class _MemoryRoundsActivityScreenState
    extends State<MemoryRoundsActivityScreen> {
  static const Color _accent = AppColors.activityMemory;

  // ---- Tiempos del juego (idénticos al comportamiento original) ----
  static const Duration _roundStartDelay = Duration(milliseconds: 300);
  static const Duration _elementDisplayTime = Duration(milliseconds: 1000);
  static const Duration _preEvaluationDelay = Duration(milliseconds: 500);
  static const Duration _feedbackDuration = Duration(milliseconds: 800);
  static const Duration _finishDelay = Duration(milliseconds: 1500);

  final MemoryRoundGenerator _generator = MemoryRoundGenerator();

  // Estado de rondas
  int _currentRound = 1;
  final List<RoundData> _completedRounds = [];

  // Estado de ronda actual
  int _clickCount = 0;

  // Cronómetro global
  DateTime? _activityStartTime;
  Timer? _globalTimer;
  int _totalSeconds = 0;

  // Secuencia de letras/números
  List<String> _targetSequence = const [];
  List<String> _userSequence = const [];
  _MemoryPhase _phase = _MemoryPhase.preparing;
  int _showingIndex = 0;

  // Feedback visual ✓/✗
  bool _showFeedback = false;
  bool _feedbackCorrect = false;

  @override
  void initState() {
    super.initState();
    _initActivity();
  }

  @override
  void dispose() {
    _globalTimer?.cancel();
    AudioService().stopSpeaking();
    super.dispose();
  }

  Future<void> _initActivity() async {
    final start = await GameInstructionsDialog.show(
      context,
      title: 'Memoria Secuencial',
      icon: Icons.memory_rounded,
      accent: _accent,
      instructions:
          'Observa las letras y los números que aparecen, y recuerda su orden. '
          'Cuando desaparezcan, toca los mismos elementos en el mismo orden. Jugarás 10 rondas.',
    );
    if (!mounted) return;
    if (!start) {
      Navigator.pop(context);
      return;
    }
    final assigned = ActivityProgressScope.of(context);
    _completedRounds.addAll(assigned?.rounds ?? []);
    _currentRound = _completedRounds.length + 1;
    _totalSeconds = assigned?.elapsedSeconds ?? 0;
    _activityStartTime = DateTime.now().subtract(
      Duration(seconds: _totalSeconds),
    );
    _startGlobalTimer();
    _startRound();
  }

  void _startGlobalTimer() {
    _globalTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) setState(() => _totalSeconds++);
    });
  }

  void _startRound() {
    _clickCount = 0;
    _userSequence = const [];
    _showingIndex = 0;
    _targetSequence = _generator.generateSequence(_currentRound);

    setState(() => _phase = _MemoryPhase.preparing);

    final round = _currentRound;
    Future.delayed(_roundStartDelay, () async {
      if (!mounted) return;
      await AudioService().speak(
        'Ronda $_currentRound de ${MemoryRoundGenerator.totalRounds}. '
        'Debes memorizar ${_targetSequence.length} elementos. ¡Atención!',
      );
      if (mounted && round == _currentRound) _showSequence();
    });
  }

  Future<void> _showSequence() async {
    if (!mounted) return;
    setState(() {
      _phase = _MemoryPhase.showing;
      _showingIndex = 0;
    });

    for (var i = 0; i < _targetSequence.length; i++) {
      if (!mounted) return;
      setState(() => _showingIndex = i);

      await Future.delayed(_elementDisplayTime);
      if (!mounted) return;
    }

    setState(() => _phase = _MemoryPhase.input);

    AudioService().speak('Ahora repite la secuencia', rate: 0.5, pitch: 1.1);
  }

  void _onElementTap(String element) {
    if (_phase != _MemoryPhase.input) return;

    setState(() {
      _clickCount++;
      _userSequence = [..._userSequence, element];
    });

    if (_userSequence.length == _targetSequence.length) {
      setState(() => _phase = _MemoryPhase.feedback);
      Future.delayed(_preEvaluationDelay, _evaluateRound);
    }
  }

  Future<void> _evaluateRound() async {
    if (!mounted) return;

    // Evaluar precisión de la secuencia (posición a posición).
    final evaluation = MemoryRoundGenerator.evaluate(
      _targetSequence,
      _userSequence,
    );

    final roundData = RoundData.calculate(
      roundNumber: _currentRound,
      clicks: _clickCount,
      hits: evaluation.hits,
      misses: evaluation.misses,
    );

    _completedRounds.add(roundData);
    ActivityProgressScope.of(
      context,
    )?.onProgress(_completedRounds, _totalSeconds);

    final accuracy = evaluation.hits / _targetSequence.length;
    final isSuccess = accuracy >= MemoryRoundGenerator.successThreshold;

    final spokenFeedback = AudioService().speak(
      isSuccess
          ? 'Excelente memoria. Ronda $_currentRound completada.'
          : 'Intenta memorizar mejor la secuencia.',
      rate: 0.5,
      pitch: isSuccess ? 1.3 : 0.9,
    );

    setState(() {
      _showFeedback = true;
      _feedbackCorrect = isSuccess;
    });

    await holdFeedback(spokenFeedback);
    if (!mounted) return;

    if (_currentRound < MemoryRoundGenerator.totalRounds) {
      Future.delayed(_feedbackDuration, () {
        if (!mounted) return;
        setState(() {
          _showFeedback = false;
          _currentRound++;
        });
        _startRound();
      });
    } else {
      Future.delayed(_finishDelay, _finishActivity);
    }
  }

  Future<void> _finishActivity() async {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    _globalTimer?.cancel();

    final result = ActivityRoundResult(
      activityId: 'sequential_memory',
      activityName: 'Memoria Secuencial',
      rounds: _completedRounds,
      startTime: _activityStartTime!,
      endTime: DateTime.now(),
      totalDuration: Duration(seconds: _totalSeconds),
    );

    await AudioService().speak(
      '¡Actividad completada! Memoria: '
      '${(result.averageAccuracy * 100).toStringAsFixed(1)} por ciento',
      rate: 0.45,
      pitch: 1.1,
    );

    if (mounted) {
      final assigned = ActivityProgressScope.of(context);
      if (assigned != null) {
        assigned.onFinish(result);
        return;
      }
      context.replaceScreen(
        RoundResultsScreen(
          result: result,
          userId: widget.userId,
          childId: widget.childId,
        ),
      );
    }
  }

  String _formatTime(int seconds) {
    final mins = seconds ~/ 60;
    final secs = seconds % 60;
    return '${mins.toString().padLeft(2, '0')}:'
        '${secs.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final compact = context.isCompactLandscape;
    final banner = MemoryPhaseBanner(
      icon: switch (_phase) {
        _MemoryPhase.showing => Icons.visibility_rounded,
        _MemoryPhase.input => Icons.touch_app_rounded,
        _ => Icons.psychology_rounded,
      },
      text: switch (_phase) {
        _MemoryPhase.showing => 'Memoriza la secuencia...',
        _MemoryPhase.input => '¡Repite la secuencia!',
        _ => 'Preparado...',
      },
    );
    final answering =
        _phase == _MemoryPhase.input || _phase == _MemoryPhase.feedback;
    final content = AnimatedSwitcher(
      duration: AppMotion.base,
      switchInCurve: AppMotion.standard,
      switchOutCurve: AppMotion.standard,
      child: _buildPhaseContent(compact),
    );
    return AppScaffold(
      accent: _accent,
      body: Padding(
        padding: compact
            ? const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.sm,
              )
            : AppSpacing.screen,
        child: Column(
          children: [
            _buildTopBar(),
            SizedBox(height: compact ? AppSpacing.sm : AppSpacing.xl),
            if (!compact) ...[banner, const SizedBox(height: AppSpacing.xl)],
            Expanded(
              child: Stack(
                children: [
                  // En celular la consigna y la secuencia van a la
                  // izquierda y las teclas a la derecha: todo a la vista.
                  if (compact)
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: FitToScreen(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                banner,
                                if (answering) ...[
                                  const SizedBox(height: AppSpacing.md),
                                  MemorySlotRow(
                                    target: _targetSequence,
                                    user: _userSequence,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.lg),
                        Expanded(flex: 3, child: content),
                      ],
                    )
                  else
                    content,
                  AnswerFeedbackOverlay(
                    show: _showFeedback,
                    correct: _feedbackCorrect,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return ActivityTopBar(
      accent: _accent,
      currentRound: _currentRound,
      totalRounds: MemoryRoundGenerator.totalRounds,
      trailing: [
        HudChip(
          icon: Icons.timer_rounded,
          label: _formatTime(_totalSeconds),
          color: _accent,
        ),
      ],
    );
  }

  Widget _buildPhaseContent(bool compact) {
    switch (_phase) {
      case _MemoryPhase.preparing:
        return const _PreparingView(key: ValueKey('preparing'));
      case _MemoryPhase.showing:
        return Center(
          key: const ValueKey('showing'),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: SequenceRevealCard(
              element: _targetSequence[_showingIndex],
              position: _showingIndex + 1,
              total: _targetSequence.length,
            ),
          ),
        );
      case _MemoryPhase.input:
      case _MemoryPhase.feedback:
        if (compact) {
          return MemoryElementGrid(
            key: const ValueKey('input'),
            elements: MemoryRoundGenerator.elements,
            enabled: _phase == _MemoryPhase.input,
            onElementTap: _onElementTap,
            fill: true,
          );
        }
        return SingleChildScrollView(
          key: const ValueKey('input'),
          child: Column(
            children: [
              MemorySlotRow(target: _targetSequence, user: _userSequence),
              const SizedBox(height: AppSpacing.xxl),
              MemoryElementGrid(
                elements: MemoryRoundGenerator.elements,
                enabled: _phase == _MemoryPhase.input,
                onElementTap: _onElementTap,
              ),
            ],
          ),
        );
    }
  }
}

/// Vista de espera entre rondas: icono grande con entrada suave.
class _PreparingView extends StatelessWidget {
  const _PreparingView({super.key});

  static const double _iconCircleSize = 120;
  static const double _iconSize = 64;
  static const double _circleAlpha = 0.12;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: FadeSlideIn(
        child: Container(
          width: _iconCircleSize,
          height: _iconCircleSize,
          decoration: BoxDecoration(
            color: AppColors.activityMemory.withValues(alpha: _circleAlpha),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.psychology_rounded,
            size: _iconSize,
            color: AppColors.activityMemory,
          ),
        ),
      ),
    );
  }
}
