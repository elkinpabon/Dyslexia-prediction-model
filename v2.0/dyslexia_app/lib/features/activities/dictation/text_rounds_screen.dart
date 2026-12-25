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
import '../shared/round_order.dart';
import 'logic/dictation_evaluator.dart';
import 'widgets/dictation_answer_field.dart';
import 'widgets/dictation_result_card.dart';
import 'widgets/listen_again_button.dart';

/// Actividad 4: Dictado Auditivo (PLOS ONE - Dyspector)
/// Audio de palabra → escribir la palabra en un campo de texto.
/// Validación ortográfica usando similitud de cadenas (PLN básico).
/// 10 rondas con palabras de dificultad progresiva.
/// Genera: clicks, hits, misses, score, accuracy, missrate para dataset.
class TextRoundsActivityScreen extends StatefulWidget {
  final String userId;
  final String childId;

  const TextRoundsActivityScreen({
    super.key,
    required this.userId,
    required this.childId,
  });

  @override
  State<TextRoundsActivityScreen> createState() =>
      _TextRoundsActivityScreenState();
}

class _TextRoundsActivityScreenState extends State<TextRoundsActivityScreen> {
  static const Color _accent = AppColors.activityDictation;

  // ---- Tiempos del juego (idénticos al comportamiento original) ----
  static const Duration _roundIntroDelay = Duration(milliseconds: 500);
  static const Duration _feedbackDuration = Duration(milliseconds: 800);
  static const Duration _finishDelay = Duration(milliseconds: 1500);

  /// Ancho máximo del área de juego (tablets en horizontal).
  static const double _maxContentWidth = 560;

  // Estado de rondas
  int _currentRound = 1;
  List<int> _order = const [];
  final List<RoundData> _completedRounds = [];

  // Estado de ronda actual
  int _clickCount = 0;
  int _correctClicks = 0;
  int _incorrectClicks = 0;

  // Cronómetro global
  DateTime? _activityStartTime;
  Timer? _globalTimer;
  int _totalSeconds = 0;

  // Input de texto
  final TextEditingController _textController = TextEditingController();
  String _userInput = '';
  bool _hasSubmitted = false;
  bool _hasText = false;

  // La actividad arranca tras la instrucción hablada.
  bool _started = false;

  // Feedback visual ✓/✗
  bool _showFeedback = false;
  bool _feedbackCorrect = false;

  String _currentWord = '';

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
    _textController.dispose();
    AudioService().stopSpeaking();
    super.dispose();
  }

  Future<void> _initActivityAsync() async {
    final start = await GameInstructionsDialog.show(
      context,
      title: 'Dictado Auditivo',
      icon: Icons.keyboard_rounded,
      accent: _accent,
      instructions:
          'Escucha la palabra, escríbela en el espacio de respuesta y pulsa Enviar. '
          'Puedes escucharla de nuevo antes de responder. Jugarás 10 rondas.',
    );
    if (!mounted) return;
    if (!start) {
      Navigator.pop(context);
      return;
    }
    final assigned = ActivityProgressScope.of(context);
    _order = shuffledRounds(
      DictationEvaluator.totalRounds,
      attemptId: assigned?.attemptId,
    );
    _completedRounds.addAll(assigned?.rounds ?? []);
    _currentRound = _completedRounds.length + 1;
    _totalSeconds = assigned?.elapsedSeconds ?? 0;
    _activityStartTime = DateTime.now().subtract(
      Duration(seconds: _totalSeconds),
    );
    setState(() => _started = true);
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
    _correctClicks = 0;
    _incorrectClicks = 0;
    _userInput = '';
    _hasSubmitted = false;
    _hasText = false;
    _textController.clear();
    _currentWord = DictationEvaluator.wordForRound(_item);

    setState(() {});

    final round = _currentRound;
    Future.delayed(_roundIntroDelay, () async {
      if (!mounted || round != _currentRound || _hasSubmitted) return;
      await AudioService().speak(
        'Ronda $_currentRound de ${DictationEvaluator.totalRounds}. '
        'Escucha la palabra y escríbela',
        rate: 0.45,
        pitch: 1.1,
      );

      if (mounted && round == _currentRound && !_hasSubmitted) _playWord();
    });
  }

  void _playWord() {
    AudioService().speak(_currentWord, rate: 0.4, pitch: 1.0);
  }

  void _onSubmit() {
    if (_hasSubmitted || _textController.text.trim().isEmpty) return;

    setState(() {
      _userInput = _textController.text.trim().toLowerCase();
      _hasSubmitted = true;
      _clickCount = _userInput.length; // cada letra es un click
    });

    _evaluateRound();
  }

  Future<void> _evaluateRound() async {
    final evaluation = DictationEvaluator.evaluate(
      userInput: _userInput,
      targetWord: _currentWord,
    );
    _correctClicks = evaluation.hits;
    _incorrectClicks = evaluation.misses;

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

    final accuracy = DictationEvaluator.accuracyFor(
      hits: _correctClicks,
      targetWord: _currentWord,
    );
    final isSuccess = accuracy >= DictationEvaluator.successThreshold;

    final spokenFeedback = AudioService().speak(
      isSuccess
          ? 'Muy bien. Ronda $_currentRound completada.'
          : 'Intenta escribir con más cuidado.',
      rate: 0.5,
      pitch: isSuccess ? 1.3 : 0.9,
    );

    setState(() {
      _showFeedback = true;
      _feedbackCorrect = isSuccess;
    });

    await holdFeedback(spokenFeedback);
    if (!mounted) return;

    if (_currentRound < DictationEvaluator.totalRounds) {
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

  void _skipRound() {
    if (_hasSubmitted) return;
    _hasSubmitted = true;
    // Contar como miss si salta.
    final roundData = RoundData.calculate(
      roundNumber: _currentRound,
      clicks: 1,
      hits: 0,
      misses: _currentWord.length,
    );

    _completedRounds.add(roundData);
    ActivityProgressScope.of(
      context,
    )?.onProgress(_completedRounds, _totalSeconds);

    if (_currentRound < DictationEvaluator.totalRounds) {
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
      activityId: 'audio_dictation',
      activityName: 'Dictado Auditivo',
      rounds: _completedRounds,
      startTime: _activityStartTime!,
      endTime: DateTime.now(),
      totalDuration: Duration(seconds: _totalSeconds),
    );

    await AudioService().speak(
      '¡Actividad completada! Precisión: '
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
    final typing = _isTypingOnPhone(context);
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
            // Con el teclado abierto en celular quedan unos 100 dp de alto:
            // la barra superior se oculta para que quepa lo que se escribe.
            if (!typing) ...[
              _buildTopBar(),
              SizedBox(height: compact ? AppSpacing.sm : AppSpacing.xl),
            ],
            Expanded(
              key: const ValueKey('dictation-body'),
              child: Stack(
                children: [
                  AnimatedSwitcher(
                    duration: AppMotion.base,
                    switchInCurve: AppMotion.standard,
                    switchOutCurve: AppMotion.standard,
                    child: _started
                        ? _buildGameArea()
                        : const _IntroView(key: ValueKey('intro')),
                  ),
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

  /// Celular en horizontal con el teclado abierto: casi no queda alto libre.
  static bool _isTypingOnPhone(BuildContext context) =>
      context.isCompactLandscape && MediaQuery.viewInsetsOf(context).bottom > 0;

  Widget _buildTopBar() {
    return ActivityTopBar(
      accent: _accent,
      currentRound: _currentRound,
      totalRounds: DictationEvaluator.totalRounds,
      trailing: [
        HudChip(
          icon: Icons.timer_rounded,
          label: _formatTime(_totalSeconds),
          color: _accent,
        ),
      ],
    );
  }

  Widget _buildGameArea() {
    final compact = context.isCompactLandscape;
    // Mientras se escribe en celular solo queda a la vista lo necesario:
    // escuchar de nuevo, la palabra escrita y enviar.
    final typing = _isTypingOnPhone(context);
    final field = DictationAnswerField(
      controller: _textController,
      enabled: !_hasSubmitted,
      dense: typing,
      onChanged: (value) => setState(() => _hasText = value.trim().isNotEmpty),
      onSubmitted: _onSubmit,
    );
    final outcome = _buildOutcome(compact, typing: typing);
    if (compact) {
      // Escuchar a la izquierda y escribir a la derecha: caben a la vez y
      // el campo queda arriba, visible aun con el teclado abierto. El campo
      // ocupa siempre el mismo lugar del árbol para no perder el foco (y con
      // él el teclado) al cambiar de disposición.
      return SingleChildScrollView(
        key: const ValueKey('game'),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 2,
              child: Column(
                children: [
                  if (!typing) ...[
                    const _DictationBanner(),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  ListenAgainButton(onTap: _playWord, dense: typing),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              flex: 3,
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: field),
                      if (typing && !_hasSubmitted) ...[
                        const SizedBox(width: AppSpacing.md),
                        AppButton(
                          label: 'Enviar',
                          icon: Icons.send_rounded,
                          color: _accent,
                          onPressed: _hasText ? _onSubmit : null,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  outcome,
                ],
              ),
            ),
          ],
        ),
      );
    }
    return SingleChildScrollView(
      key: const ValueKey('game'),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxContentWidth),
          child: Column(
            children: [
              const _DictationBanner(),
              const SizedBox(height: AppSpacing.xxl),
              ListenAgainButton(onTap: _playWord),
              const SizedBox(height: AppSpacing.xxl),
              field,
              const SizedBox(height: AppSpacing.xxl),
              outcome,
            ],
          ),
        ),
      ),
    );
  }

  /// Botones para responder o, ya enviada, la corrección de la ronda.
  Widget _buildOutcome(bool compact, {bool typing = false}) {
    final buttonSize = compact ? AppButtonSize.medium : AppButtonSize.large;
    // Escribiendo en celular «Enviar» va junto al campo; aquí abajo quedaría
    // tapado por el teclado.
    if (typing && !_hasSubmitted) return const SizedBox.shrink();
    return AnimatedSwitcher(
      duration: AppMotion.base,
      switchInCurve: AppMotion.standard,
      switchOutCurve: AppMotion.standard,
      child: _hasSubmitted
          ? DictationResultCard(
              key: const ValueKey('result'),
              targetWord: _currentWord,
              userInput: _userInput,
              accuracy: DictationEvaluator.accuracyFor(
                hits: _correctClicks,
                targetWord: _currentWord,
              ),
              isSuccess: _feedbackCorrect,
            )
          : Wrap(
              key: const ValueKey('actions'),
              alignment: WrapAlignment.center,
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.sm,
              children: [
                AppButton(
                  label: 'Enviar',
                  icon: Icons.send_rounded,
                  size: buttonSize,
                  color: _accent,
                  onPressed: _hasText ? _onSubmit : null,
                ),
                const SizedBox(width: AppSpacing.lg),
                AppButton.ghost(
                  label: 'Saltar',
                  icon: Icons.skip_next_rounded,
                  size: buttonSize,
                  color: _accent,
                  onPressed: _skipRound,
                ),
              ],
            ),
    );
  }
}

/// Banner de instrucción de la actividad de dictado.
class _DictationBanner extends StatelessWidget {
  const _DictationBanner();

  static const double _iconSize = 32;
  static const double _fillAlpha = 0.10;
  static const double _borderAlpha = 0.35;
  static const double _borderWidth = 1.6;

  @override
  Widget build(BuildContext context) {
    const accent = AppColors.activityDictation;
    final compact = context.isCompactLandscape;
    return Container(
      width: double.infinity,
      padding: compact
          ? const EdgeInsets.all(AppSpacing.md)
          : const EdgeInsets.symmetric(
              horizontal: AppSpacing.xxl,
              vertical: AppSpacing.lg,
            ),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: _fillAlpha),
        borderRadius: AppRadius.lgAll,
        border: Border.all(
          color: accent.withValues(alpha: _borderAlpha),
          width: _borderWidth,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.headset_rounded, size: _iconSize, color: accent),
          const SizedBox(width: AppSpacing.md),
          Flexible(
            child: Text(
              'Escucha y escribe',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: accent,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Vista mientras se escucha la instrucción inicial hablada.
class _IntroView extends StatelessWidget {
  const _IntroView({super.key});

  static const double _iconCircleSize = 120;
  static const double _iconSize = 64;
  static const double _circleAlpha = 0.12;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: FadeSlideIn(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: _iconCircleSize,
              height: _iconCircleSize,
              decoration: BoxDecoration(
                color: AppColors.activityDictation.withValues(
                  alpha: _circleAlpha,
                ),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.headset_rounded,
                size: _iconSize,
                color: AppColors.activityDictation,
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text(
              'Escucha las instrucciones...',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: AppColors.activityDictation,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
