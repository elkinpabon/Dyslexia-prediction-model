import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:logger/logger.dart';

import '../api_exception.dart';
import 'instruction_speech_client.dart';
import 'speech_playback.dart';

enum SpeechState { idle, loading, playing }

class _SpeechRequest {
  final String text;
  final double speed;
  final Object? owner;
  final cancelled = Completer<void>();
  Future<bool>? work;
  _SpeechRequest(this.text, this.speed, this.owner);
  void cancel() {
    if (!cancelled.isCompleted) cancelled.complete();
  }
}

/// Una sola locución activa. Las peticiones repetidas se unen, no reinician
/// el reproductor. Cancelar libera a los llamadores aunque siga una descarga.
class AudioService {
  static final ValueNotifier<String?> lastError = ValueNotifier(null);
  static final ValueNotifier<SpeechState> state = ValueNotifier(
    SpeechState.idle,
  );
  static final AudioService _instance = AudioService._internal();
  factory AudioService() => debugOverride ?? _instance;

  /// Sustituye la voz en las pruebas de pantallas: las actividades piden el
  /// servicio directamente y sin esto dependerían de la red y del altavoz.
  @visibleForTesting
  static AudioService? debugOverride;
  AudioService._internal();
  AudioService.withDependencies({
    required InstructionSpeechClient speechClient,
    required SpeechPlayback playback,
  }) : _speechClient = speechClient,
       _speechPlayback = playback;

  final _logger = Logger();
  InstructionSpeechClient? _speechClient;
  SpeechPlayback? _speechPlayback;
  _SpeechRequest? _current;
  Future<void>? _stopTail;
  InstructionSpeechClient get _speech =>
      _speechClient ??= InstructionSpeechClient();
  SpeechPlayback get _playback =>
      _speechPlayback ??= InstructionSpeechPlayback();

  Future<void> initializeTts() async {
    _speechClient ??= InstructionSpeechClient();
    _speechPlayback ??= InstructionSpeechPlayback();
  }

  double _speed(double? rate) => rate != null && rate.isFinite
      ? double.parse((rate / 0.45 * 0.9).clamp(0.7, 1.2).toStringAsFixed(2))
      : 0.9;

  /// Prepara solo la frase que se va a utilizar a continuación. No reproduce.
  Future<void> prepare(String text, {double? rate}) async {
    if (text.trim().isEmpty) return;
    try {
      await _speech.synthesize(text.trim(), speed: _speed(rate));
    } catch (_) {
      /* La reproducción explícita presentará el error si persiste. */
    }
  }

  Future<void> _stopNative() {
    final work = (_stopTail ?? Future<void>.value()).then(
      (_) => _playback.stop(),
    );
    _stopTail = work.catchError((Object _) {});
    return work;
  }

  /// Devuelve true si la frase llegó a reproducirse completa.
  Future<bool> speak(
    String text, {
    double? rate,
    double? pitch,
    Object? owner,
  }) {
    text = text.trim();
    if (text.isEmpty) return Future.value(false);
    final speed = _speed(rate);
    final active = _current;
    if (active != null &&
        active.text == text &&
        active.speed == speed &&
        identical(active.owner, owner)) {
      return active.work!;
    }
    active?.cancel();
    final request = _SpeechRequest(text, speed, owner);
    final completion = Completer<bool>();
    request.work = completion.future;
    _current = request;
    lastError.value = null;
    state.value = SpeechState.loading;
    unawaited(
      _run(
        request,
      ).then(completion.complete, onError: completion.completeError),
    );
    return completion.future;
  }

  Future<bool> _run(_SpeechRequest request) async {
    try {
      // Preparar red y detener la locución anterior en paralelo.
      final ready = Future.wait<Object>([
        _speech.synthesize(request.text, speed: request.speed),
        _stopNative().then<Object>((_) => true),
      ]).then<Uint8List?>((values) => values.first as Uint8List);
      final bytes = await Future.any<Uint8List?>([
        ready,
        request.cancelled.future.then<Uint8List?>((_) => null),
      ]);
      if (bytes == null || !identical(_current, request)) return false;
      state.value = SpeechState.playing;
      await Future.any<void>([_playback.play(bytes), request.cancelled.future]);
      return !request.cancelled.isCompleted && identical(_current, request);
    } catch (error) {
      if (identical(_current, request)) {
        lastError.value = error is ApiException
            ? error.message
            : 'No se pudo reproducir la voz. Comprueba la conexión.';
        _logger.e('No se pudo reproducir la voz: $error');
      }
      return false;
    } finally {
      if (identical(_current, request)) {
        _current = null;
        state.value = SpeechState.idle;
      }
    }
  }

  Future<void> speakWithPause(
    String text, {
    double? rate,
    double? pitch,
    Duration pause = const Duration(milliseconds: 800),
    Object? owner,
  }) async {
    await speak(text, rate: rate, pitch: pitch, owner: owner);
    await Future<void>.delayed(pause);
  }

  Future<void> stopSpeaking({Object? owner}) async {
    final current = _current;
    if (owner != null && !identical(current?.owner, owner)) return;
    current?.cancel();
    _current = null;
    state.value = SpeechState.idle;
    try {
      await _stopNative();
    } catch (error) {
      _logger.w('No se pudo detener la voz: $error');
    }
  }

  void dispose() {
    _current?.cancel();
    _current = null;
    state.value = SpeechState.idle;
    unawaited(
      _stopNative().then((_) => _playback.dispose()).catchError((Object error) {
        _logger.w('No se pudo cerrar la voz: $error');
      }),
    );
  }
}
