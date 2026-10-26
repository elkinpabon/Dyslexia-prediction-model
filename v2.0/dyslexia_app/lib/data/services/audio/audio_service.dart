import 'dart:async';

import 'package:logger/logger.dart';
import 'package:flutter/foundation.dart';

import '../api_service.dart';

import 'instruction_speech_client.dart';
import 'speech_playback.dart';

/// Lectura centralizada con la voz del backend, sin captura de micrófono.
/// Conserva el contrato de las actividades: await speak espera al fin del audio.
class AudioService {
  static final ValueNotifier<String?> lastError = ValueNotifier(null);
  static final AudioService _instance = AudioService._internal();
  factory AudioService() => _instance;
  AudioService._internal();

  AudioService.withDependencies({
    required InstructionSpeechClient speechClient,
    required SpeechPlayback playback,
  }) : _speechClient = speechClient,
       _speechPlayback = playback;

  final _logger = Logger();
  InstructionSpeechClient? _speechClient;
  SpeechPlayback? _speechPlayback;

  // Hot reload conserva el singleton y no vuelve a ejecutar su constructor.
  // Inicializar al usar evita campos null en instancias previas a la migración.
  InstructionSpeechClient get _speech =>
      _speechClient ??= InstructionSpeechClient();
  SpeechPlayback get _playback =>
      _speechPlayback ??= InstructionSpeechPlayback();
  int _generation = 0;

  /// Compatibilidad con el bootstrap; no genera audio ni consume la API.
  Future<void> initializeTts() async {
    _speechClient ??= InstructionSpeechClient();
    _speechPlayback ??= InstructionSpeechPlayback();
  }

  Future<void> speak(String text, {double? rate, double? pitch}) async {
    if (text.trim().isEmpty) return;
    final generation = ++_generation;
    lastError.value = null;
    try {
      await _playback.stop();
      if (generation != _generation) return;
      // Se conserva rate para los dictados lentos. No se altera el tono de la voz;
      // pitch sigue aceptándose para no romper los llamadores existentes.
      final speed = rate != null && rate.isFinite
          ? (rate / 0.45 * 0.9).clamp(0.7, 1.2).toDouble()
          : 0.9;
      final audio = await _speech.synthesize(text.trim(), speed: speed);
      // No reproducir respuestas antiguas al salir de una pantalla o al repetir.
      if (generation != _generation) return;
      await _playback.play(audio);
    } catch (error) {
      if (generation == _generation) {
        lastError.value = error is ApiException
            ? error.message
            : 'No se pudo reproducir la voz. Comprueba la conexión con el servidor.';
        _logger.e('No se pudo reproducir la voz: $error');
      }
    }
  }

  Future<void> speakWithPause(
    String text, {
    double? rate,
    double? pitch,
    Duration pause = const Duration(milliseconds: 800),
  }) async {
    await speak(text, rate: rate, pitch: pitch);
    await Future<void>.delayed(pause);
  }

  Future<void> stopSpeaking() async {
    ++_generation;
    try {
      await _playback.stop();
    } catch (error) {
      _logger.e('No se pudo detener el audio: $error');
    }
  }

  void dispose() {
    ++_generation;
    unawaited(_playback.dispose());
  }
}
