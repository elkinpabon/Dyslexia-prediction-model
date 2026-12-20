import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../data/models/round_data.dart';
import '../../../data/models/screening_progress.dart';
import '../../../data/services/audio/audio_service.dart';
import '../models/screening_phase.dart';
import '../models/screening_task_bank.dart';

/// Estado y lógica completa del test de cribado (32 mini-tareas, 7 fases).
///
/// Contiene TODO lo que no es UI: avance de tareas, generación de estímulos,
/// métricas por ronda (clicks/hits/misses → RoundData), reintentos, TTS y
/// construcción del resultado final. La pantalla solo compone widgets y
/// escucha con [ListenableBuilder].
///
/// El total de 32 tareas es el contrato exacto que consume el modelo ML. Todas
/// las tareas del niño cuentan para la predicción. La semántica
/// clicks/hits/misses por ronda no debe cambiar: de ella derivan las features
/// de distribución del backend.
class ScreeningTestController extends ChangeNotifier {
  ScreeningTestController({
    required this.userId,
    required this.childId,
    AudioService? audioService,
    ScreeningProgress? resumeFrom,
  }) : _audio = audioService ?? AudioService(),
       _resumeFrom = resumeFrom;

  final String userId;
  final String childId;
  final AudioService _audio;

  /// Progreso guardado de un test interrumpido; si no es null, el test
  /// continúa desde esa tarea con las rondas ya completadas.
  final ScreeningProgress? _resumeFrom;

  static const int totalTasks = ScreeningPhases.totalTasks;

  /// La UI muestra la secuencia de modales de inicio de fase (transición en
  /// blanco → instrucciones → cuenta regresiva) y retorna cuando terminan.
  Future<void> Function(
    int activityNumber,
    ScreeningPhaseConfig phase,
    bool isFirstOfType,
  )?
  onShowPhaseIntro;

  /// La UI navega a la pantalla de resultados con el payload final.
  void Function(ActivityRoundResult result)? onFinished;

  /// Se emite tras completar cada tarea con el estado reanudable del
  /// test; la pantalla lo persiste para poder continuar tras una
  /// interrupción.
  void Function(ScreeningProgress progress)? onProgressChanged;

  // ---- Estado de sesión ----
  int _currentTask = 0;
  final List<RoundData> _completedRounds = [];
  DateTime? _sessionStartTime;
  DateTime? _taskStartTime;
  bool _isProcessing = false;

  // Control de modales: el modal inicia ACTIVO y la tarea se inicializa
  // solo después de cerrarlo.
  bool _modalActive = true;
  bool _taskInitialized = false;

  // ---- Métricas de la tarea actual ----
  int _currentClicks = 0;
  int _currentHits = 0;
  int _currentMisses = 0;
  final List<int> _reactionTimes = [];

  // ---- Estado de la tarea actual ----
  Map<String, dynamic> _taskState = {};

  // Bloqueo de clicks múltiples (dictado y velocidad).
  bool _taskAnswered = false;

  // Contador de fallos consecutivos para reintentos.
  // Lógica: permite hasta 3 intentos por tarea; cada intento (acierto o
  // fallo) se cuenta en la métrica final.
  int _consecutiveMisses = 0;

  // ---- Feedback visual (no afecta métricas) ----
  bool _showFeedback = false;
  bool _lastAnswerCorrect = false;
  Timer? _feedbackTimer;

  /// Cronómetro de sesión: solo reconstruye el chip del HUD que lo escucha
  /// (ValueListenableBuilder), nunca el árbol completo.
  final ValueNotifier<int> elapsedSeconds = ValueNotifier<int>(0);
  Timer? _clock;

  bool _disposed = false;

  // ---- Getters para la UI ----
  int get currentTask => _currentTask;
  bool get isProcessing => _isProcessing;
  bool get modalActive => _modalActive;
  bool get taskInitialized => _taskInitialized;
  bool get showFeedback => _showFeedback;
  bool get lastAnswerCorrect => _lastAnswerCorrect;
  Map<String, dynamic> get taskState => _taskState;
  ScreeningPhaseConfig get phase => ScreeningPhases.forTask(_currentTask);

  /// Índice de la tarea actual dentro de su fase (0-based).
  int get _phaseTaskIndex => _currentTask - phase.firstTask;

  // ========== CICLO DE VIDA ==========

  /// Arranca el test: cronómetro + modal de la primera fase.
  ///
  /// Si hay progreso guardado ([_resumeFrom]), continúa desde la tarea
  /// siguiente con las rondas y el tiempo ya acumulados.
  void start() {
    final resume = _resumeFrom;
    if (resume != null) {
      _currentTask = resume.nextTask.clamp(0, totalTasks - 1);
      _completedRounds.addAll(resume.rounds);
      elapsedSeconds.value = resume.elapsedSeconds;
    }

    // El inicio de sesión se retrocede para que el cronómetro continúe
    // desde el tiempo acumulado del intento anterior.
    _sessionStartTime = DateTime.now().subtract(
      Duration(seconds: resume?.elapsedSeconds ?? 0),
    );
    if (_completedRounds.length == totalTasks) {
      _finishTest();
      return;
    }
    _taskStartTime = DateTime.now();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      elapsedSeconds.value = DateTime.now()
          .difference(_sessionStartTime!)
          .inSeconds;
    });
    _requestPhaseIntro();
  }

  @override
  void dispose() {
    _disposed = true;
    _clock?.cancel();
    _feedbackTimer?.cancel();
    elapsedSeconds.dispose();
    _audio.stopSpeaking();
    super.dispose();
  }

  // ========== FLUJO DE FASES ==========

  Future<void> _requestPhaseIntro() async {
    final config = phase;
    // El intro solo ocurre al inicio de cada fase, por lo que la tarea
    // actual es siempre la primera de su tipo.
    final isFirstOfType = _currentTask == config.firstTask;

    await onShowPhaseIntro?.call(_currentTask, config, isFirstOfType);
    if (_disposed) return;

    // AHORA sí inicializar la tarea - DESPUÉS de cerrar el modal.
    _modalActive = false;
    _taskInitialized = true;
    _initializeTaskState();
    notifyListeners();
  }

  void _initializeTaskState() {
    _currentClicks = 0;
    _currentHits = 0;
    _currentMisses = 0;
    _consecutiveMisses = 0;
    _reactionTimes.clear();
    _showFeedback = false;
    _taskAnswered = false;

    // Capturar _taskStartTime de forma precisa después de que la UI esté
    // lista (sincronizado con el ciclo de rendering, como el original).
    Future.microtask(() {
      _taskStartTime = DateTime.now();
    });

    switch (phase.phase) {
      case ScreeningPhase.visual:
        _initVisualTask();
      case ScreeningPhase.auditory:
        _initAuditoryTask();
      case ScreeningPhase.memory:
        _initMemoryTask();
      case ScreeningPhase.dictation:
        _initDictationTask();
      case ScreeningPhase.speed:
        _initSpeedTask();
      case ScreeningPhase.wrongLetter:
        _initWrongLetterTask();
      case ScreeningPhase.completeWord:
        _initCompleteWordTask();
    }
  }

  // ========== TAREAS VISUALES ==========

  void _initVisualTask() {
    final bank = ScreeningTaskBank.visualTasks;
    _taskState = Map<String, dynamic>.from(bank[_phaseTaskIndex]);
    _generateVisualGrid();
  }

  /// Genera la cuadrícula de letras (misma lógica que el original:
  /// 1 target + 70% distractores + relleno aleatorio sin target, mezclado).
  void _generateVisualGrid() {
    final target = _taskState['target'] as String;
    final distractor = _taskState['distractor'] as String;
    final gridSize = _taskState['gridSize'] as Map;
    final totalCells = (gridSize['rows'] as int) * (gridSize['cols'] as int);

    final random = Random(202600 + _currentTask);
    final letters = <String>[target];
    final distractorCount = (totalCells * 0.7).toInt();
    for (int i = 0; i < distractorCount && letters.length < totalCells; i++) {
      letters.add(distractor);
    }
    final fillerLetters = [distractor, 'o', 'a', 'e'];
    while (letters.length < totalCells) {
      letters.add(fillerLetters[random.nextInt(fillerLetters.length)]);
    }
    letters.shuffle(random);
    _taskState['letters'] = letters;
  }

  Future<void> handleVisualTap(String selected) async {
    if (_isProcessing) return;
    _registerClick(selected == _taskState['target']);
    await _completeTask();
  }

  // ========== TAREAS AUDITIVAS ==========

  void _initAuditoryTask() {
    // Copia del task para que el shuffle no modifique el banco original.
    final bank = ScreeningTaskBank.auditoryTasks;
    _taskState = Map<String, dynamic>.from(bank[_phaseTaskIndex]);
    _taskState['played'] = false;

    // Shuffle determinista con seed basada en la tarea (como el original).
    final options = List<String>.from(_taskState['options'] as List);
    options.shuffle(Random(202600 + _currentTask));
    _taskState['options'] = options;
  }

  Future<void> playAuditorySound() => _playStimulus('sound');

  Future<void> handleAuditoryTap(String selected) async {
    if (!_canAnswerAudioTask) return;
    _registerClick(selected == _taskState['target']);
    await _completeTask();
  }

  // ========== TAREAS DE MEMORIA ==========

  void _initMemoryTask() {
    final taskIndex = _phaseTaskIndex;
    final lengths = ScreeningTaskBank.memorySequenceLengths;
    final length = lengths[taskIndex % lengths.length];

    final allLetters = List<String>.from(ScreeningTaskBank.spanishAlphabet);
    allLetters.shuffle(Random(202600 + _currentTask));
    final sequence = allLetters.take(length).toList();

    _taskState = {
      'sequence': sequence,
      'length': length,
      'phase': 'showing', // 'showing', 'hidden', 'reproducing'
      'userInput': <String>[],
      'showingIndex': 0,
      'instruction': '',
      'difficulty': taskIndex + 1,
    };

    _startSequenceDisplay();
  }

  Future<void> _startSequenceDisplay() async {
    _taskState['phase'] = 'showing';
    _taskState['showingIndex'] = 0;
    notifyListeners();

    final sequence = _taskState['sequence'] as List<String>;

    // Mismos tiempos que el original (600/900/400/600 ms).
    for (int i = 0; i < sequence.length; i++) {
      await Future.delayed(const Duration(milliseconds: 600));
      if (_disposed) return;
      _taskState['showingIndex'] = i;
      notifyListeners();
      await _audio.speak(sequence[i]);
      await Future.delayed(const Duration(milliseconds: 900));
      if (_disposed) return;
    }

    await Future.delayed(const Duration(milliseconds: 400));
    if (_disposed) return;
    _taskState['phase'] = 'hidden';
    notifyListeners();

    await Future.delayed(const Duration(milliseconds: 600));
    if (_disposed) return;
    _taskState['phase'] = 'reproducing';
    notifyListeners();
  }

  Future<void> handleMemoryInput(String letter) async {
    if (_isProcessing || _taskState['phase'] != 'reproducing') return;

    final sequence = _taskState['sequence'] as List<String>;
    final userInput = _taskState['userInput'] as List<String>;
    if (userInput.length >= sequence.length) return;

    _recordReactionTime();
    _currentClicks++;
    userInput.add(letter);

    final currentIndex = userInput.length - 1;
    notifyListeners();

    if (currentIndex < sequence.length) {
      if (letter == sequence[currentIndex]) {
        _currentHits++;
      } else {
        _currentMisses++;
      }
    }

    if (userInput.length >= sequence.length) {
      await Future.delayed(const Duration(milliseconds: 100));
      await _completeTask();
    }
  }

  // ========== TAREAS DE DICTADO ==========

  void _initDictationTask() {
    final bank = ScreeningTaskBank.dictationWords;
    _taskState = Map<String, dynamic>.from(bank[_phaseTaskIndex]);
    _taskState['played'] = false;
  }

  Future<void> playDictationWord() => _playStimulus('audio');

  bool get _canAnswerAudioTask =>
      !_isProcessing &&
      !_taskAnswered &&
      _taskState['played'] == true &&
      _taskState['playing'] != true;

  Future<void> _playStimulus(String key) async {
    final task = _taskState;
    if (_isProcessing || task['playing'] == true) return;
    final text = task[key];
    if (text is! String) return;
    task['playing'] = true;
    notifyListeners();
    final played = await _audio.speak(text);
    if (_disposed || !identical(task, _taskState)) return;
    task['playing'] = false;
    task['played'] = task['played'] == true || played;
    notifyListeners();
  }

  Future<void> handleDictationTap(String selected) async {
    if (!_canAnswerAudioTask) return;
    _registerClick(selected == _taskState['word']);
    await _completeTask();
  }

  // ========== TAREAS DE VELOCIDAD ==========

  void _initSpeedTask() {
    final bank = ScreeningTaskBank.speedSentences;
    _taskState = Map<String, dynamic>.from(bank[_phaseTaskIndex]);
  }

  Future<void> handleSpeedAnswer(bool userSaysCorrect) async {
    if (_isProcessing || _taskAnswered) return;
    final hasError = _taskState['hasError'] as bool;
    final isCorrect =
        (userSaysCorrect && !hasError) || (!userSaysCorrect && hasError);
    _registerClick(isCorrect);
    await _completeTask();
  }

  // ========== TAREAS DE LETRA INTRUSA ==========

  void _initWrongLetterTask() {
    final bank = ScreeningTaskBank.wrongLetterTasks;
    _taskState = Map<String, dynamic>.from(bank[_phaseTaskIndex]);
  }

  Future<void> handleWrongLetterTap(int index) async {
    if (_isProcessing) return;
    _registerClick(index == _taskState['wrongIndex']);
    await _completeTask();
  }

  // ========== TAREAS DE COMPLETAR PALABRA ==========

  void _initCompleteWordTask() {
    final bank = ScreeningTaskBank.completeWordTasks;
    _taskState = Map<String, dynamic>.from(bank[_phaseTaskIndex]);
  }

  Future<void> handleCompleteWordTap(String letter) async {
    if (_isProcessing) return;
    _registerClick(letter == _taskState['missingLetter']);
    await _completeTask();
  }

  // ========== AYUDA CONTEXTUAL ==========

  Future<void> speakHelp(String helpText) => _audio.speak(helpText);

  // ========== MÉTRICAS Y AVANCE ==========

  void _recordReactionTime() {
    final clickTime = DateTime.now();
    _reactionTimes.add(
      clickTime.difference(_taskStartTime ?? clickTime).inMilliseconds,
    );
  }

  /// Registra un click con su tiempo de reacción y su resultado.
  void _registerClick(bool isCorrect) {
    _recordReactionTime();
    _currentClicks++;
    if (isCorrect) {
      _currentHits++;
    } else {
      _currentMisses++;
    }
  }

  Future<void> _completeTask() async {
    if (_isProcessing) return;

    // Validación crítica de invariante de métricas.
    assert(
      _currentClicks == _currentHits + _currentMisses,
      'ERROR: Invariant violated! '
      'clicks($_currentClicks) != hits($_currentHits) + misses($_currentMisses)',
    );

    // Si no hay fallos acumulados, la tarea fue correcta.
    final wasCorrect = _currentMisses == 0;
    _flashFeedback(wasCorrect);

    if (wasCorrect) {
      _consecutiveMisses = 0;
      await _proceedToNextTask();
      return;
    }

    _consecutiveMisses++;
    if (_consecutiveMisses >= 3) {
      // Después de 3 fallos, ir a la siguiente ronda (sin reintentos).
      _consecutiveMisses = 0;
      await _proceedToNextTask();
      return;
    }

    // 1er o 2do fallo: permitir reintento manteniendo los fallos contados
    // (_currentClicks/_currentHits/_currentMisses NO se resetean).
    _isProcessing = false;
    _taskAnswered = false;
    _reactionTimes.clear();

    if (phase.phase == ScreeningPhase.memory) {
      // Reiniciar completamente la secuencia de memoria.
      _taskState['userInput'] = <String>[];
      _taskState['showingIndex'] = 0;
      _taskState['phase'] = 'showing';
      notifyListeners();
      _startSequenceDisplay();
    } else {
      if (phase.phase == ScreeningPhase.visual) {
        // El original regeneraba la cuadrícula en cada rebuild del reintento.
        _generateVisualGrid();
      }
      notifyListeners();
    }
  }

  Future<void> _proceedToNextTask() async {
    final previousType = phase.activityType;

    _isProcessing = true;
    _taskAnswered = true;
    notifyListeners();

    // Tiempo de reacción medio del último intento de la tarea (en los
    // reintentos la lista se reinicia, así que refleja el intento final).
    final avgReactionMs = _reactionTimes.isEmpty
        ? null
        : (_reactionTimes.reduce((a, b) => a + b) / _reactionTimes.length)
              .round();

    _completedRounds.add(
      RoundData.calculate(
        roundNumber: _currentTask + 1,
        clicks: _currentClicks,
        hits: _currentHits,
        misses: _currentMisses,
        avgReactionMs: avgReactionMs,
      ),
    );

    // Estado reanudable: si el test se interrumpe aquí, la próxima
    // sesión puede continuar en la tarea siguiente.
    onProgressChanged?.call(
      ScreeningProgress(
        userId: userId,
        childId: childId,
        nextTask: _currentTask + 1,
        rounds: List<RoundData>.from(_completedRounds),
        elapsedSeconds: elapsedSeconds.value,
        savedAt: DateTime.now(),
      ),
    );

    // Delay mínimo para animación (idéntico al original).
    await Future.delayed(const Duration(milliseconds: 100));
    if (_disposed) return;

    if (_currentTask < totalTasks - 1) {
      _currentClicks = 0;
      _currentHits = 0;
      _currentMisses = 0;
      _reactionTimes.clear();
      _taskAnswered = false;
      _currentTask++;
      _isProcessing = false;
      _taskInitialized = false;

      final nextType = phase.activityType;
      if (previousType != nextType) {
        // Cambio de fase: mostrar la secuencia de modales de introducción.
        _modalActive = true;
        notifyListeners();
        _requestPhaseIntro();
      } else {
        // Misma fase: reiniciar inmediatamente sin modal.
        _taskInitialized = true;
        _initializeTaskState();
        notifyListeners();
      }
    } else {
      _finishTest();
    }
  }

  void _finishTest() {
    if (_disposed) return;

    final endTime = DateTime.now();
    final activityResult = ActivityRoundResult(
      activityId: 'screening_test',
      activityName: 'Test de Cribado',
      childId: childId,
      rounds: _completedRounds,
      startTime: _sessionStartTime ?? endTime,
      endTime: endTime,
      totalDuration: endTime.difference(_sessionStartTime ?? endTime),
    );

    onFinished?.call(activityResult);
  }

  // ========== FEEDBACK VISUAL ==========

  /// Flash breve (✓/✗) sin bloquear la interacción ni alterar el flujo.
  void _flashFeedback(bool correct) {
    _lastAnswerCorrect = correct;
    _showFeedback = true;
    _feedbackTimer?.cancel();
    _feedbackTimer = Timer(const Duration(milliseconds: 700), () {
      if (_disposed) return;
      _showFeedback = false;
      notifyListeners();
    });
  }
}
