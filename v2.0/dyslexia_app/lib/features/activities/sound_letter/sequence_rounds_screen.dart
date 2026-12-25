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
import '../shared/round_order.dart';
import '../shared/game_instructions_dialog.dart';
import 'logic/sequence_rounds_logic.dart';
import 'widgets/listen_panel.dart';
import 'widgets/selection_result_banner.dart';

/// Actividad 2: Correspondencia Sonido-Letra (PLOS ONE - Dyspector).
///
/// Audio de fonema → seleccionar la letra correcta entre confundibles.
/// Detecta confusión de letras visualmente similares (b/d/p/q, m/n, f/v).
/// 10 rondas; genera clicks, hits, misses, score, accuracy y missrate.
class SequenceRoundsActivityScreen extends StatefulWidget {
  final String userId;
  final String childId;

  const SequenceRoundsActivityScreen({
    super.key,
    required this.userId,
    required this.childId,
  });

  @override
  State<SequenceRoundsActivityScreen> createState() =>
      _SequenceRoundsActivityScreenState();
}

class _SequenceRoundsActivityScreenState
    extends State<SequenceRoundsActivityScreen> {
  // ---- Tiempos del flujo de juego ----
  static const Duration _roundInstructionDelay = Duration(milliseconds: 500);
  static const Duration _nextRoundDelay = Duration(milliseconds: 2500);

  static const Color _accent = AppColors.activitySoundLetter;
  static const int _totalRounds = SequenceRoundsLogic.totalRounds;

  static const double _optionSize = 130;
  static const double _optionFontSize = 56;

  final SequenceRoundsLogic _logic = SequenceRoundsLogic();
  final AudioService _audio = AudioService();

  // Estado de rondas
  int _currentRound = 1;
  List<int> _order = const [];
  final List<RoundData> _completedRounds = [];

  // Estado de ronda actual
  int _clickCount = 0;
  int _correctClicks = 0;
  int _incorrectClicks = 0;
  String _targetLetter = '';
  List<String> _optionLetters = const [];
  String? _selectedLetter;
  bool _showFeedback = false;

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
      title: 'Sonido-Letra',
      icon: Icons.hearing_rounded,
      accent: _accent,
      instructions:
          'Escucha el sonido y toca la letra que le corresponde entre las opciones. '
          'Puedes volver a escuchar el sonido cuando lo necesites. Jugarás 10 rondas.',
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
    final config = _logic.roundFor(_item);

    setState(() {
      _clickCount = 0;
      _correctClicks = 0;
      _incorrectClicks = 0;
      _targetLetter = config.target;
      _optionLetters = _logic.shuffledOptionsFor(_item);
      _selectedLetter = null;
      _showFeedback = false;
    });

    // Instrucción y luego el fonema.
    final round = _currentRound;
    Future.delayed(_roundInstructionDelay, () async {
      if (mounted && round == _currentRound && _selectedLetter == null) {
        await _audio.speak(
          'Ronda $_currentRound de $_totalRounds. Escucha el sonido, y selecciona la letra correcta.',
        );

        if (mounted && round == _currentRound && _selectedLetter == null) {
          _playPhonemeSound(config.audio);
        }
      }
    });
  }

  void _playPhonemeSound(String phoneme) {
    _audio.speak(phoneme, rate: 0.3, pitch: 1.0);
  }

  void _onRepeatAudio() {
    _playPhonemeSound(_logic.roundFor(_item).audio);
  }

  void _onLetterTap(String letter) {
    if (_selectedLetter != null) return; // Ya seleccionó.

    setState(() {
      _clickCount++;
      _selectedLetter = letter;
      _showFeedback = true;

      if (letter == _targetLetter) {
        _correctClicks++;
      } else {
        _incorrectClicks++;
      }
    });

    _evaluateRound();
  }

  Future<void> _evaluateRound() async {
    final isCorrect = _selectedLetter == _targetLetter;

    final roundData = RoundData.calculate(
      roundNumber: _currentRound,
      clicks: _clickCount,
      hits: _correctClicks,
      misses: _incorrectClicks,
    );
    _completedRounds.add(roundData);
    ActivityProgressScope.of(
      context,
    )?.onProgress(_completedRounds, _totalSeconds);

    if (isCorrect) {
      await _audio.speak(
        '¡Correcto! Es la letra $_targetLetter',
        rate: 0.5,
        pitch: 1.2,
      );
    } else {
      await _audio.speak(
        'Incorrecto. Era la letra $_targetLetter',
        rate: 0.5,
        pitch: 0.8,
      );
    }

    if (!mounted) return;
    // Avanzar solo cuando terminó la locución.
    Future.delayed(_nextRoundDelay, () {
      if (!mounted) return;
      if (_currentRound < _totalRounds) {
        setState(() => _currentRound++);
        _startRound();
      } else {
        _finishActivity();
      }
    });
  }

  Future<void> _finishActivity() async {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    _globalTimer?.cancel();

    final result = ActivityRoundResult(
      activityId: 'sound_letter_correspondence',
      activityName: 'Correspondencia Sonido-Letra',
      rounds: _completedRounds,
      startTime: _activityStartTime!,
      endTime: DateTime.now(),
      totalDuration: Duration(seconds: _totalSeconds),
    );

    await _audio.speak(
      '¡Actividad completada! Precisión promedio: ${(result.averageAccuracy * 100).toStringAsFixed(1)} por ciento',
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

  OptionTileState _stateFor(String letter) {
    if (!_showFeedback) {
      return _selectedLetter == letter
          ? OptionTileState.selected
          : OptionTileState.idle;
    }
    if (letter == _targetLetter) return OptionTileState.correct;
    if (letter == _selectedLetter) return OptionTileState.incorrect;
    return OptionTileState.disabled;
  }

  @override
  Widget build(BuildContext context) {
    final compact = context.isCompactLandscape;
    final banner = _showFeedback
        ? SelectionResultBanner(
            correct: _selectedLetter == _targetLetter,
            selectedLetter: _selectedLetter ?? '',
            targetLetter: _targetLetter,
          )
        : null;
    return ActivityShell(
      title: 'Correspondencia Sonido-Letra',
      subtitle: 'Escucha y elige la letra',
      accent: _accent,
      currentRound: _currentRound,
      totalRounds: _totalRounds,
      elapsedSeconds: _totalSeconds,
      child: _optionLetters.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Panel izquierdo: escuchar / repetir el sonido.
                Expanded(
                  flex: 2,
                  child: compact
                      ? FitToScreen(
                          child: ListenPanel(
                            accent: _accent,
                            onRepeat: _onRepeatAudio,
                          ),
                        )
                      : LayoutBuilder(
                          builder: (context, constraints) =>
                              SingleChildScrollView(
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    minHeight: constraints.maxHeight,
                                  ),
                                  child: ListenPanel(
                                    accent: _accent,
                                    onRepeat: _onRepeatAudio,
                                  ),
                                ),
                              ),
                        ),
                ),
                SizedBox(width: compact ? AppSpacing.lg : AppSpacing.xxl),
                // Área de juego: opciones grandes + feedback.
                Expanded(
                  flex: 3,
                  child: Stack(
                    children: [
                      AnimatedSwitcher(
                        duration: AppMotion.slow,
                        switchInCurve: AppMotion.standard,
                        switchOutCurve: AppMotion.standard,
                        child: compact
                            ? _CompactRoundOptions(
                                key: ValueKey(_currentRound),
                                options: _optionLetters,
                                stateFor: _stateFor,
                                onLetterTap: _onLetterTap,
                                banner: banner,
                              )
                            : SingleChildScrollView(
                                key: ValueKey(_currentRound),
                                child: _RoundOptions(
                                  options: _optionLetters,
                                  stateFor: _stateFor,
                                  onLetterTap: _onLetterTap,
                                  banner: banner,
                                ),
                              ),
                      ),
                      AnswerFeedbackOverlay(
                        show: _showFeedback,
                        correct: _selectedLetter == _targetLetter,
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

/// Opciones de la ronda en un celular horizontal: las letras se reparten
/// para ser lo más grandes posible sin deslizar y el resultado ocupa un
/// hueco fijo, así nada se mueve al responder.
class _CompactRoundOptions extends StatelessWidget {
  final List<String> options;
  final OptionTileState Function(String letter) stateFor;
  final ValueChanged<String> onLetterTap;
  final Widget? banner;

  const _CompactRoundOptions({
    super.key,
    required this.options,
    required this.stateFor,
    required this.onLetterTap,
    this.banner,
  });

  static const double _bannerSlot = 68;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final fit = GridFit.best(
          count: options.length,
          space: Size(
            constraints.maxWidth,
            constraints.maxHeight - _bannerSlot - AppSpacing.sm,
          ),
          spacing: AppSpacing.lg,
          maxCell: _SequenceRoundsActivityScreenState._optionSize,
        );
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Ocupa todo el ancho para que las letras queden centradas.
            SizedBox(width: constraints.maxWidth),
            SizedBox(
              width: fit.width,
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: fit.spacing,
                runSpacing: fit.spacing,
                children: [
                  for (final letter in options)
                    OptionTile(
                      text: letter,
                      width: fit.cell,
                      height: fit.cell,
                      padding: EdgeInsets.zero,
                      fontSize: fit.cell * 0.43,
                      accent: AppColors.activitySoundLetter,
                      state: stateFor(letter),
                      onTap: () => onLetterTap(letter),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: _bannerSlot,
              child: AnimatedSwitcher(
                duration: AppMotion.base,
                switchInCurve: AppMotion.playful,
                child: banner == null
                    ? const SizedBox.shrink()
                    : FittedBox(fit: BoxFit.scaleDown, child: banner),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Opciones de letras de la ronda (grandes, en cuadrícula 2x2 fluida)
/// más el banner de resultado cuando ya se respondió.
class _RoundOptions extends StatelessWidget {
  final List<String> options;
  final OptionTileState Function(String letter) stateFor;
  final ValueChanged<String> onLetterTap;
  final Widget? banner;

  const _RoundOptions({
    required this.options,
    required this.stateFor,
    required this.onLetterTap,
    this.banner,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.xl,
          runSpacing: AppSpacing.xl,
          children: [
            for (final letter in options)
              OptionTile(
                text: letter,
                width: _SequenceRoundsActivityScreenState._optionSize,
                height: _SequenceRoundsActivityScreenState._optionSize,
                fontSize: _SequenceRoundsActivityScreenState._optionFontSize,
                accent: AppColors.activitySoundLetter,
                state: stateFor(letter),
                onTap: () => onLetterTap(letter),
              ),
          ],
        ),
        // Banner de resultado con aparición suave.
        AnimatedSwitcher(
          duration: AppMotion.base,
          switchInCurve: AppMotion.playful,
          child: banner == null
              ? const SizedBox(height: AppSpacing.huge)
              : Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xxl),
                  child: banner,
                ),
        ),
      ],
    );
  }
}
