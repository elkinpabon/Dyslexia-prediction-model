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
import '../shared/activity_progress_scope.dart';
import '../shared/round_order.dart';
import '../shared/game_instructions_dialog.dart';
import '../shared/game_script.dart';
import 'logic/speed_rounds_logic.dart';
import 'widgets/round_result_card.dart';
import 'widgets/sentence_board.dart';

/// Actividad 5: Detección de Errores Ortográficos (PLOS ONE - Dyspector).
///
/// Muestra frases con 1-2 palabras mal escritas; el niño toca las
/// palabras incorrectas. Métricas: clicks (toques), hits (errores
/// identificados), misses (falsos positivos).
class SpeedRoundsActivityScreen extends StatefulWidget {
  final String userId;
  final String childId;

  const SpeedRoundsActivityScreen({
    super.key,
    required this.userId,
    required this.childId,
  });

  @override
  State<SpeedRoundsActivityScreen> createState() =>
      _SpeedRoundsActivityScreenState();
}

class _SpeedRoundsActivityScreenState extends State<SpeedRoundsActivityScreen> {
  // ---- Tiempos del flujo de juego ----
  static const Duration _roundInstructionDelay = Duration(milliseconds: 300);
  static const Duration _advanceAfterSubmitDelay = Duration(milliseconds: 800);
  static const Duration _finalRoundDelay = Duration(milliseconds: 1500);

  static const Color _accent = AppColors.activitySpelling;
  static const int _totalRounds = SpeedRoundsLogic.totalRounds;

  final SpeedRoundsLogic _logic = SpeedRoundsLogic();
  final AudioService _audio = AudioService();

  // Estado de rondas
  int _currentRound = 1;
  List<int> _order = const [];
  final List<RoundData> _completedRounds = [];

  // Estado de ronda actual
  int _clickCount = 0;
  final Set<int> _tappedIndices = {};
  bool _hasSubmitted = false;
  SpellingSentence? _sentence;
  SpellingEvaluation? _evaluation;

  // Cronómetro global
  DateTime? _activityStartTime;
  Timer? _globalTimer;
  int _totalSeconds = 0;

  /// Ejercicio que toca en la ronda actual.
  int get _item => _order[_currentRound - 1];

  @override
  void initState() {
    super.initState();
    _initActivityAsync();
  }

  @override
  void dispose() {
    _globalTimer?.cancel();
    AudioService().stopSpeaking();
    super.dispose();
  }

  Future<void> _initActivityAsync() async {
    final start = await GameInstructionsDialog.show(
      context,
      title: 'Errores Ortográficos',
      icon: Icons.spellcheck_rounded,
      accent: _accent,
      instructions: GameScript.spellingInstructions,
      audio: _audio,
    );
    if (!mounted) return;
    if (!start) {
      Navigator.pop(context);
      return;
    }
    final assigned = ActivityProgressScope.of(context);
    _order = shuffledRounds(_totalRounds, attemptId: assigned?.attemptId);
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
      if (mounted) setState(() => _totalSeconds++);
    });
  }

  void _startRound() {
    setState(() {
      _clickCount = 0;
      _tappedIndices.clear();
      _hasSubmitted = false;
      _evaluation = null;
      _sentence = _logic.sentenceFor(_item);
    });

    Future.delayed(_roundInstructionDelay, () {
      if (mounted) {
        _audio.speak(GameScript.spellingRound);
      }
    });
  }

  void _onWordTap(int index) {
    if (_hasSubmitted) return;

    setState(() {
      if (_tappedIndices.contains(index)) {
        _tappedIndices.remove(index);
      } else {
        _tappedIndices.add(index);
      }
      _clickCount = _tappedIndices.length;
    });
  }

  void _onSubmit() {
    if (_hasSubmitted) return;

    setState(() => _hasSubmitted = true);
    _evaluateRound();
  }

  Future<void> _evaluateRound() async {
    final sentence = _sentence!;
    final evaluation = SpeedRoundsLogic.evaluate(
      tappedIndices: _tappedIndices,
      sentence: sentence,
    );
    setState(() => _evaluation = evaluation);

    final roundData = RoundData.calculate(
      roundNumber: _currentRound,
      clicks: _clickCount,
      hits: evaluation.hits,
      misses: evaluation.falsePositives,
    );
    _completedRounds.add(roundData);
    ActivityProgressScope.of(
      context,
    )?.onProgress(_completedRounds, _totalSeconds);

    await holdFeedback(
      _audio.speak(
        evaluation.isSuccess ? GameScript.excellent : GameScript.almost,
        rate: 0.5,
        pitch: evaluation.isSuccess ? 1.3 : 0.9,
      ),
    );

    if (!mounted) return;
    if (_currentRound < _totalRounds) {
      Future.delayed(_advanceAfterSubmitDelay, () {
        if (mounted) {
          setState(() => _currentRound++);
          _startRound();
        }
      });
    } else {
      Future.delayed(_finalRoundDelay, () {
        if (mounted) _finishActivity();
      });
    }
  }

  void _skipRound() {
    if (_hasSubmitted) return;
    _hasSubmitted = true;
    final roundData = RoundData.calculate(
      roundNumber: _currentRound,
      clicks: 0,
      hits: 0,
      misses: _sentence!.errorIndices.length,
    );
    _completedRounds.add(roundData);
    ActivityProgressScope.of(
      context,
    )?.onProgress(_completedRounds, _totalSeconds);

    if (_currentRound < _totalRounds) {
      setState(() => _currentRound++);
      _startRound();
    } else {
      _finishActivity();
    }
  }

  Future<void> _finishActivity() async {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    _globalTimer?.cancel();

    final result = ActivityRoundResult(
      activityId: 'spelling_error_detection',
      activityName: 'Detección de Errores Ortográficos',
      rounds: _completedRounds,
      startTime: _activityStartTime!,
      endTime: DateTime.now(),
      totalDuration: Duration(seconds: _totalSeconds),
    );

    await _audio.speak(GameScript.finished, rate: 0.45, pitch: 1.1);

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

  @override
  Widget build(BuildContext context) {
    final sentence = _sentence;
    final compact = context.isCompactLandscape;

    return ActivityShell(
      title: 'Errores Ortográficos',
      subtitle: 'Toca las palabras mal escritas',
      accent: _accent,
      currentRound: _currentRound,
      totalRounds: _totalRounds,
      elapsedSeconds: _totalSeconds,
      child: sentence == null
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                Builder(
                  builder: (context) {
                    final round = Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        LumiSays(
                          text: 'Toca las palabras mal escritas',
                          mood: MascotMood.think,
                          onTap: () => _audio.speak(GameScript.spellingRound),
                        ),
                        SizedBox(
                          height: compact ? AppSpacing.sm : AppSpacing.xxl,
                        ),
                        AnimatedSwitcher(
                          duration: AppMotion.slow,
                          switchInCurve: AppMotion.standard,
                          switchOutCurve: AppMotion.standard,
                          child: SentenceBoard(
                            key: ValueKey(_currentRound),
                            sentence: sentence,
                            tappedIndices: _tappedIndices,
                            submitted: _hasSubmitted,
                            accent: _accent,
                            onWordTap: _onWordTap,
                          ),
                        ),
                        SizedBox(
                          height: compact ? AppSpacing.md : AppSpacing.xxl,
                        ),
                        _buildBottomBar(),
                      ],
                    );
                    // En celular la frase y el botón de enviar se ven
                    // juntos, sin deslizar.
                    return compact
                        ? FitToScreen(child: round)
                        : Center(child: SingleChildScrollView(child: round));
                  },
                ),
                AnswerFeedbackOverlay(
                  show: _hasSubmitted && _evaluation != null,
                  correct: _evaluation?.isSuccess ?? false,
                ),
              ],
            ),
    );
  }

  /// Barra inferior: enviar/saltar antes de responder, resultado después.
  Widget _buildBottomBar() {
    final evaluation = _evaluation;

    return AnimatedSwitcher(
      duration: AppMotion.base,
      switchInCurve: AppMotion.playful,
      child: _hasSubmitted && evaluation != null
          ? Center(
              key: const ValueKey('result'),
              child: RoundResultCard(evaluation: evaluation),
            )
          : Wrap(
              key: const ValueKey('actions'),
              alignment: WrapAlignment.center,
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.sm,
              children: [
                AppButton(
                  label: 'Enviar respuesta',
                  icon: Icons.check_circle_rounded,
                  color: _accent,
                  size: context.isCompactLandscape
                      ? AppButtonSize.medium
                      : AppButtonSize.large,
                  onPressed: _tappedIndices.isEmpty ? null : _onSubmit,
                ),
                AppButton.outline(
                  label: 'Saltar',
                  icon: Icons.skip_next_rounded,
                  color: _accent,
                  onPressed: _skipRound,
                ),
              ],
            ),
    );
  }
}
