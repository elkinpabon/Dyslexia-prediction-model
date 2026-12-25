import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/round_data.dart';
import '../../../data/services/audio/audio_service.dart';
import '../../../shared/widgets/widgets.dart';
import '../../results/screens/round_results_screen.dart';
import '../shared/activity_shell.dart';
import '../shared/activity_progress_scope.dart';
import '../shared/game_instructions_dialog.dart';
import 'logic/visual_discrimination_logic.dart';
import 'widgets/letter_grid.dart';
import 'widgets/target_letter_panel.dart';

/// Actividad 1: Discriminación Visual de Letras Confundibles.
///
/// Basada en Dyspector y PLOS ONE — detecta confusión b/d/p/q.
/// El niño busca todas las letras iguales a la letra objetivo.
/// Métricas: clicks, hits, misses, score, accuracy, missrate.
class VisualDiscriminationActivityScreen extends StatefulWidget {
  final String userId;
  final String childId;

  const VisualDiscriminationActivityScreen({
    super.key,
    required this.userId,
    required this.childId,
  });

  @override
  State<VisualDiscriminationActivityScreen> createState() =>
      _VisualDiscriminationActivityScreenState();
}

class _VisualDiscriminationActivityScreenState
    extends State<VisualDiscriminationActivityScreen> {
  // ---- Tiempos del flujo de juego (sin números mágicos en el código) ----
  static const Duration _roundInstructionDelay = Duration(milliseconds: 300);
  static const Duration _roundFeedbackDelay = Duration(milliseconds: 500);
  static const Duration _nextRoundDelay = Duration(seconds: 2);
  static const Duration _tapFlashDuration = Duration(milliseconds: 600);

  static const Color _accent = AppColors.activityVisual;
  static const int _totalRounds = VisualDiscriminationLogic.totalRounds;

  final VisualDiscriminationLogic _logic = VisualDiscriminationLogic();
  final AudioService _audio = AudioService();

  // Estado de rondas
  int _currentRound = 1;
  final List<RoundData> _completedRounds = [];

  // Estado de ronda actual
  int _clicks = 0;
  int _hits = 0;
  int _misses = 0;
  VisualRoundSpec? _spec;
  final Set<int> _selectedIndices = {};
  bool _roundCompleted = false;

  // Cronómetro global
  DateTime? _activityStartTime;
  Timer? _globalTimer;
  int _totalSeconds = 0;

  // Feedback visual del último toque
  bool _showTapFeedback = false;
  bool _lastTapCorrect = false;
  Timer? _tapFeedbackTimer;

  @override
  void initState() {
    super.initState();
    _initActivityAsync();
  }

  @override
  void dispose() {
    _globalTimer?.cancel();
    _tapFeedbackTimer?.cancel();
    AudioService().stopSpeaking();
    super.dispose();
  }

  Future<void> _initActivityAsync() async {
    final start = await GameInstructionsDialog.show(
      context,
      title: 'Discriminación Visual',
      icon: Icons.visibility_rounded,
      accent: _accent,
      instructions:
          'Busca y toca todas las letras iguales a la letra que aparece como modelo. '
          'Mira con atención: algunas letras se parecen mucho. Jugarás 10 rondas.',
      audio: _audio,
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
    _globalTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _totalSeconds++);
      }
    });
  }

  void _startRound() {
    setState(() {
      _clicks = 0;
      _hits = 0;
      _misses = 0;
      _selectedIndices.clear();
      _roundCompleted = false;
      _spec = _logic.generateRound(_currentRound);
    });

    // Instrucción por voz.
    final round = _currentRound;
    Future.delayed(_roundInstructionDelay, () {
      if (mounted && round == _currentRound && !_roundCompleted) {
        _audio.speak(
          'Ronda $_currentRound de $_totalRounds. Busca todas las letras ${_spec!.targetLetter}. '
          'Toca cada una que encuentres.',
        );
      }
    });
  }

  void _onLetterTap(int index) {
    final spec = _spec;
    if (spec == null || _roundCompleted || _selectedIndices.contains(index)) {
      return;
    }

    final isCorrect = spec.correctIndices.contains(index);

    setState(() {
      _clicks++;
      _selectedIndices.add(index);

      if (isCorrect) {
        _hits++;
      } else {
        _misses++;
      }

      _lastTapCorrect = isCorrect;
      _showTapFeedback = true;
    });

    _tapFeedbackTimer?.cancel();
    _tapFeedbackTimer = Timer(_tapFlashDuration, () {
      if (mounted) setState(() => _showTapFeedback = false);
    });

    // Verificar si completó la ronda.
    if (VisualDiscriminationLogic.isRoundComplete(
      selected: _selectedIndices,
      correct: spec.correctIndices,
      totalTiles: spec.letters.length,
    )) {
      _completeRound();
    }
  }

  Future<void> _completeRound() async {
    _roundCompleted = true;
    final spec = _spec!;

    // Calcular métricas finales (mismo cálculo que la versión original).
    final actualMisses = spec.correctIndices.length - _hits;
    final finalMisses = _misses + actualMisses;

    final roundData = RoundData(
      roundNumber: _currentRound,
      clicks: _clicks,
      hits: _hits,
      misses: finalMisses,
      score: _hits,
      accuracy: _clicks > 0 ? _hits / _clicks : 0.0,
      missrate: _clicks > 0 ? finalMisses / _clicks : 0.0,
      timestamp: DateTime.now(),
    );
    _completedRounds.add(roundData);
    ActivityProgressScope.of(
      context,
    )?.onProgress(_completedRounds, _totalSeconds);

    // Feedback de voz.
    final accuracy = (roundData.accuracy * 100).toInt();
    await Future<void>.delayed(_roundFeedbackDelay);
    if (!mounted) return;
    await _audio.speak(
      accuracy >= 80
          ? '¡Muy bien! Ronda completada.'
          : '¡Buen intento! Ronda completada.',
      rate: 0.45,
      pitch: 1.1,
    );
    if (!mounted) return;
    if (_currentRound < _totalRounds) {
      Future.delayed(_nextRoundDelay, () {
        if (mounted) {
          setState(() => _currentRound++);
          _startRound();
        }
      });
    } else {
      Future.delayed(_nextRoundDelay, () {
        if (mounted) _finishActivity();
      });
    }
  }

  Future<void> _finishActivity() async {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    _globalTimer?.cancel();
    final endTime = DateTime.now();
    final duration = endTime.difference(_activityStartTime!);

    final result = ActivityRoundResult(
      activityId: 'visual_discrimination',
      activityName: 'Discriminación Visual',
      rounds: _completedRounds,
      startTime: _activityStartTime!,
      endTime: endTime,
      totalDuration: duration,
    );

    await _audio.speak(
      '¡Actividad completada! Has completado las $_totalRounds rondas.',
      rate: 0.45,
      pitch: 1.2,
    );

    if (!mounted) return;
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

  @override
  Widget build(BuildContext context) {
    final spec = _spec;
    final compact = context.isCompactLandscape;

    return ActivityShell(
      title: 'Discriminación Visual',
      subtitle: 'Encuentra las letras iguales',
      accent: _accent,
      currentRound: _currentRound,
      totalRounds: _totalRounds,
      elapsedSeconds: _totalSeconds,
      child: spec == null
          ? const Center(child: CircularProgressIndicator())
          : Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Panel izquierdo: letra objetivo + métricas en vivo.
                Expanded(
                  flex: 2,
                  child: Builder(
                    builder: (context) {
                      final panel = TargetLetterPanel(
                        targetLetter: spec.targetLetter,
                        accent: _accent,
                        clicks: _clicks,
                        hits: _hits,
                        misses: _misses,
                      );
                      return compact
                          ? FitToScreen(child: panel)
                          : SingleChildScrollView(child: panel);
                    },
                  ),
                ),
                SizedBox(width: compact ? AppSpacing.lg : AppSpacing.xxl),
                // Área de juego: grid de letras + flash de feedback. En
                // celular recibe más ancho: es lo que el niño toca.
                Expanded(
                  flex: compact ? 5 : 3,
                  child: Stack(
                    children: [
                      AnimatedSwitcher(
                        duration: AppMotion.slow,
                        switchInCurve: AppMotion.standard,
                        switchOutCurve: AppMotion.standard,
                        child: LetterGrid(
                          key: ValueKey(_currentRound),
                          spec: spec,
                          selectedIndices: _selectedIndices,
                          accent: _accent,
                          onLetterTap: _onLetterTap,
                        ),
                      ),
                      AnswerFeedbackOverlay(
                        show: _showTapFeedback,
                        correct: _lastTapCorrect,
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
