import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../data/models/round_data.dart';
import '../../../data/models/screening_progress.dart';
import '../../../data/services/audio/audio_service.dart';
import '../models/lumi_script.dart';
import '../models/screening_phase.dart';
import '../models/screening_task_bank.dart';

/// Una parada del recorrido: su fase y cuántas de sus tareas están hechas.
typedef JourneyStop = ({ScreeningPhaseConfig phase, int done});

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
///
/// Las fases, sus tareas y las opciones se presentan en orden aleatorio. Cada
/// ronda conserva en [RoundData.taskNumber] qué tarea fue, de modo que el
/// modelo recibe siempre las 32 en el orden del banco.
class ScreeningTestController extends ChangeNotifier {
  ScreeningTestController({
    required this.userId,
    required this.childId,
    AudioService? audioService,
    ScreeningProgress? resumeFrom,
    Random? random,
  }) : _audio = audioService ?? AudioService(),
       _resumeFrom = resumeFrom,
       _random = random ?? Random();

  final String userId;
  final String childId;
  final AudioService _audio;
  final Random _random;

  /// Progreso guardado de un test interrumpido; si no es null, el test
  /// continúa desde esa tarea con las rondas ya completadas.
  final ScreeningProgress? _resumeFrom;

  static const int totalTasks = ScreeningPhases.totalTasks;
  static const int maxAttempts = 3;

  /// Pausa tras cada respuesta, igual si se acierta o se falla.
  static const Duration answerPause = Duration(milliseconds: 500);

  /// Sin conexión no se deja al niño esperando a la voz.
  static const Duration _voiceLimit = Duration(seconds: 12);
  final Object _voiceOwner = Object();

  /// La UI muestra a Lumi explicando la fase y retorna cuando el niño empieza.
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
  /// Posición dentro de la sesión; [_order] indica qué tarea del banco toca.
  int _currentTask = 0;
  List<int> _order = List.generate(totalTasks, (index) => index);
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

  /// Intentos hechos en la tarea actual: termina al acertar o al tercero.
  int _attempts = 0;

  /// Cambia en cada intento para que la vista entre con la misma transición
  /// al reintentar que al avanzar.
  int _presentation = 0;

  bool _showFeedback = false;

  /// Lo que dice Lumi en su globo.
  String _lumiText = '';

  /// Cronómetro de sesión. No se muestra al niño: ver correr el tiempo
  /// presiona; solo se guarda con el resultado.
  final ValueNotifier<int> elapsedSeconds = ValueNotifier<int>(0);
  Timer? _clock;

  bool _disposed = false;

  // ---- Getters para la UI ----
  int get currentTask => _currentTask;
  bool get isProcessing => _isProcessing;
  bool get modalActive => _modalActive;
  bool get taskInitialized => _taskInitialized;
  bool get showFeedback => _showFeedback;
  int get presentation => _presentation;
  String get lumiText => _lumiText;

  /// Las siete paradas en el orden en que se recorren.
  List<JourneyStop> get journey {
    final done = <ScreeningPhaseConfig, int>{};
    for (final (index, task) in _order.indexed) {
      done.update(
        ScreeningPhases.forTask(task),
        (count) => count + (index < _completedRounds.length ? 1 : 0),
        ifAbsent: () => index < _completedRounds.length ? 1 : 0,
      );
    }
    return [
      for (final MapEntry(:key, :value) in done.entries)
        (phase: key, done: value),
    ];
  }

  Map<String, dynamic> get taskState => _taskState;
  ScreeningPhaseConfig get phase => ScreeningPhases.forTask(currentTaskId);

  /// Tarea del banco que se muestra (0-based).
  int get currentTaskId => _order[_currentTask];

  /// Índice de la tarea actual dentro de su fase (0-based).
  int get _phaseTaskIndex => currentTaskId - phase.firstTask;

  // ========== CICLO DE VIDA ==========

  /// Arranca el test: cronómetro + modal de la primera fase.
  ///
  /// Si hay progreso guardado ([_resumeFrom]), continúa con las tareas que
  /// faltan y el tiempo ya acumulado.
  void start() {
    final resume = _resumeFrom;
    if (resume != null) {
      _currentTask = resume.nextTask.clamp(0, totalTasks - 1);
      _completedRounds.addAll(resume.rounds);
      elapsedSeconds.value = resume.elapsedSeconds;
    }
    _order = _buildOrder();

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
    elapsedSeconds.dispose();
    _audio.stopSpeaking(owner: _voiceOwner);
    super.dispose();
  }

  // ========== FLUJO DE FASES ==========

  /// Tareas ya hechas y, después, las pendientes mezcladas. Se mantienen
  /// agrupadas por fase para no repetir las instrucciones en cada tarea; al
  /// reanudar se termina primero la fase que quedó a medias.
  List<int> _buildOrder() {
    final done = [for (final round in _completedRounds) round.taskId - 1];
    final phases = [...ScreeningPhases.all]..shuffle(_random);
    if (done.isNotEmpty) {
      final last = ScreeningPhases.forTask(done.last);
      phases
        ..remove(last)
        ..insert(0, last);
    }
    return [
      ...done,
      for (final config in phases)
        ...[
          for (var i = 0; i < config.taskCount; i++)
            if (!done.contains(config.firstTask + i)) config.firstTask + i,
        ]..shuffle(_random),
    ];
  }

  Future<void> _requestPhaseIntro() async {
    final config = phase;
    final isFirstOfType = !_order
        .take(_currentTask)
        .any((task) => ScreeningPhases.forTask(task) == config);

    await onShowPhaseIntro?.call(_currentTask, config, isFirstOfType);
    if (_disposed) return;

    // AHORA sí inicializar la tarea - DESPUÉS de cerrar el modal.
    _modalActive = false;
    _startTask();
  }

  void _startTask() {
    _currentClicks = 0;
    _currentHits = 0;
    _currentMisses = 0;
    _attempts = 0;
    _taskInitialized = true;
    _presentTask();
  }

  /// Muestra la tarea actual, sea el primer intento o un reintento.
  void _presentTask() {
    _presentation++;
    _reactionTimes.clear();
    _isProcessing = false;
    _lumiText = LumiScript.prompt(phase.phase, _presentation);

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
    notifyListeners();
    if (phase.phase != ScreeningPhase.memory) _guide();
  }

  // ========== LUMI ==========

  Future<bool> _say(String text) => _audio
      .speak(text, owner: _voiceOwner)
      .timeout(_voiceLimit, onTimeout: () => false);

  /// Lumi dice qué hay que hacer y, si la tarea se escucha, pronuncia
  /// después el estímulo. El niño puede responder o repetir sin esperarla.
  Future<void> _guide() async {
    final task = _taskState;
    final stimulus = switch (phase.phase) {
      ScreeningPhase.auditory => 'sound',
      ScreeningPhase.dictation => 'audio',
      _ => null,
    };
    if (stimulus != null) {
      unawaited(_audio.prepare(task[stimulus] as String));
    }
    await _say(_lumiText);
    if (_disposed || stimulus == null || !identical(task, _taskState)) return;
    if (task['played'] == true || task['playing'] == true) return;
    await _playStimulus(stimulus);
  }

  /// Lumi explica la tarea con más detalle, sin interrumpir un estímulo.
  Future<void> speakHelp() async {
    final memoryBusy =
        phase.phase == ScreeningPhase.memory &&
        _taskState['phase'] != 'reproducing';
    if (_isProcessing || memoryBusy || _taskState['playing'] == true) return;
    _lumiText = phase.helpText;
    notifyListeners();
    await _say(_lumiText);
  }

  /// Copia del estímulo con sus opciones mezcladas, sin tocar el banco.
  Map<String, dynamic> _withShuffledOptions(Map<String, dynamic> task) => {
    ...task,
    'options': List<String>.from(task['options'] as List)..shuffle(_random),
  };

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

    final letters = <String>[target];
    final distractorCount = (totalCells * 0.7).toInt();
    for (int i = 0; i < distractorCount && letters.length < totalCells; i++) {
      letters.add(distractor);
    }
    final fillerLetters = [distractor, 'o', 'a', 'e'];
    while (letters.length < totalCells) {
      letters.add(fillerLetters[_random.nextInt(fillerLetters.length)]);
    }
    letters.shuffle(_random);
    _taskState['letters'] = letters;
  }

  Future<void> handleVisualTap(String selected) async {
    if (_isProcessing) return;
    await _answer(selected == _taskState['target']);
  }

  // ========== TAREAS AUDITIVAS ==========

  void _initAuditoryTask() {
    _taskState = _withShuffledOptions(
      ScreeningTaskBank.auditoryTasks[_phaseTaskIndex],
    );
    _taskState['played'] = false;
  }

  Future<void> playAuditorySound() => _playStimulus('sound');

  Future<void> handleAuditoryTap(String selected) async {
    if (!_canAnswerAudioTask) return;
    await _answer(selected == _taskState['target']);
  }

  // ========== TAREAS DE MEMORIA ==========

  void _initMemoryTask() {
    final taskIndex = _phaseTaskIndex;
    final lengths = ScreeningTaskBank.memorySequenceLengths;
    final length = lengths[taskIndex % lengths.length];

    // El reintento repite la misma secuencia.
    final sequence = _attempts > 0
        ? _taskState['sequence'] as List<String>
        : ([
            ...ScreeningTaskBank.spanishAlphabet,
          ]..shuffle(_random)).take(length).toList();

    _taskState = {
      'sequence': sequence,
      'length': length,
      'phase': 'showing', // 'showing', 'hidden', 'reproducing'
      'userInput': <String>[],
      'showingIndex': -1,
      'instruction': '',
      'difficulty': taskIndex + 1,
    };

    _startSequenceDisplay();
  }

  Future<void> _startSequenceDisplay() async {
    _taskState['phase'] = 'showing';
    // -1: el tren aún no enseña ninguna letra.
    _taskState['showingIndex'] = -1;
    notifyListeners();

    final sequence = _taskState['sequence'] as List<String>;
    // Con las letras ya descargadas, el ritmo es igual para todas.
    for (final letter in sequence) {
      unawaited(_audio.prepare(letter));
    }
    await _say(_lumiText);
    if (_disposed) return;

    // Mismos tiempos que el original (600/900/400/600 ms).
    for (int i = 0; i < sequence.length; i++) {
      await Future.delayed(const Duration(milliseconds: 600));
      if (_disposed) return;
      _taskState['showingIndex'] = i;
      notifyListeners();
      await _say(sequence[i]);
      if (_disposed) return;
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
    _lumiText = LumiScript.memoryTurn;
    notifyListeners();
    await _say(_lumiText);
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
      await _completeTask(correct: listEquals(userInput, sequence));
    }
  }

  // ========== TAREAS DE DICTADO ==========

  void _initDictationTask() {
    _taskState = _withShuffledOptions(
      ScreeningTaskBank.dictationWords[_phaseTaskIndex],
    );
    _taskState['played'] = false;
  }

  Future<void> playDictationWord() => _playStimulus('audio');

  bool get _canAnswerAudioTask =>
      !_isProcessing &&
      _taskState['played'] == true &&
      _taskState['playing'] != true;

  Future<void> _playStimulus(String key) async {
    final task = _taskState;
    if (_isProcessing || task['playing'] == true) return;
    final text = task[key];
    if (text is! String) return;
    task['playing'] = true;
    notifyListeners();
    final played = await _say(text);
    if (_disposed || !identical(task, _taskState)) return;
    task['playing'] = false;
    task['played'] = task['played'] == true || played;
    notifyListeners();
  }

  Future<void> handleDictationTap(String selected) async {
    if (!_canAnswerAudioTask) return;
    await _answer(selected == _taskState['word']);
  }

  // ========== TAREAS DE VELOCIDAD ==========

  void _initSpeedTask() {
    final bank = ScreeningTaskBank.speedSentences;
    _taskState = Map<String, dynamic>.from(bank[_phaseTaskIndex]);
  }

  Future<void> handleSpeedAnswer(bool userSaysCorrect) async {
    if (_isProcessing) return;
    final hasError = _taskState['hasError'] as bool;
    final isCorrect =
        (userSaysCorrect && !hasError) || (!userSaysCorrect && hasError);
    await _answer(isCorrect);
  }

  // ========== TAREAS DE LETRA INTRUSA ==========

  void _initWrongLetterTask() {
    final bank = ScreeningTaskBank.wrongLetterTasks;
    _taskState = Map<String, dynamic>.from(bank[_phaseTaskIndex]);
  }

  Future<void> handleWrongLetterTap(int index) async {
    if (_isProcessing) return;
    await _answer(index == _taskState['wrongIndex']);
  }

  // ========== TAREAS DE COMPLETAR PALABRA ==========

  void _initCompleteWordTask() {
    _taskState = _withShuffledOptions(
      ScreeningTaskBank.completeWordTasks[_phaseTaskIndex],
    );
  }

  Future<void> handleCompleteWordTap(String letter) async {
    if (_isProcessing) return;
    await _answer(letter == _taskState['missingLetter']);
  }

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

  Future<void> _answer(bool isCorrect) {
    _registerClick(isCorrect);
    return _completeTask(correct: isCorrect);
  }

  /// Cierra el intento. Todos los intentos cuentan en las métricas; la tarea
  /// termina al acertar o al agotar [maxAttempts].
  Future<void> _completeTask({required bool correct}) async {
    if (_isProcessing) return;

    // Validación crítica de invariante de métricas.
    assert(
      _currentClicks == _currentHits + _currentMisses,
      'ERROR: Invariant violated! '
      'clicks($_currentClicks) != hits($_currentHits) + misses($_currentMisses)',
    );

    _attempts++;
    final finished = correct || _attempts >= maxAttempts;
    if (finished) _recordRound();

    // Lo que se ve es idéntico al acertar y al fallar: confirmación neutra,
    // misma pausa y misma transición de entrada.
    _isProcessing = true;
    _showFeedback = true;
    unawaited(_audio.stopSpeaking(owner: _voiceOwner));
    notifyListeners();
    await Future.delayed(answerPause);
    if (_disposed) return;
    _showFeedback = false;

    if (!finished) {
      _presentTask();
    } else if (_currentTask == totalTasks - 1) {
      _finishTest();
    } else {
      _advance();
    }
  }

  void _recordRound() {
    // Tiempo de reacción medio del último intento de la tarea.
    final avgReactionMs = _reactionTimes.isEmpty
        ? null
        : (_reactionTimes.reduce((a, b) => a + b) / _reactionTimes.length)
              .round();

    _completedRounds.add(
      RoundData.calculate(
        roundNumber: _currentTask + 1,
        taskNumber: currentTaskId + 1,
        clicks: _currentClicks,
        hits: _currentHits,
        misses: _currentMisses,
        avgReactionMs: avgReactionMs,
      ),
    );

    // Estado reanudable: si el test se interrumpe aquí, la próxima
    // sesión puede continuar con las tareas que faltan.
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
  }

  void _advance() {
    final previousPhase = phase.phase;
    _currentTask++;
    if (phase.phase == previousPhase) {
      _startTask();
      return;
    }
    // Cambio de fase: mostrar la secuencia de modales de introducción.
    _taskInitialized = false;
    _modalActive = true;
    _isProcessing = false;
    notifyListeners();
    _requestPhaseIntro();
  }

  void _finishTest() {
    if (_disposed) return;

    final endTime = DateTime.now();
    final activityResult = ActivityRoundResult(
      activityId: 'screening_test',
      activityName: 'Prueba de cribado',
      childId: childId,
      rounds: _completedRounds,
      startTime: _sessionStartTime ?? endTime,
      endTime: endTime,
      totalDuration: endTime.difference(_sessionStartTime ?? endTime),
    );

    onFinished?.call(activityResult);
  }
}
