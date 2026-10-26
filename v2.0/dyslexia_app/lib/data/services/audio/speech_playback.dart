import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

abstract class SpeechPlayback {
  /// Se completa al terminar la locución, o al cancelar con [stop].
  Future<void> play(Uint8List bytes);
  Future<void> stop();
  Future<void> dispose();
}

class InstructionSpeechPlayback implements SpeechPlayback {
  // Se crea al primer uso, sin activar audio ni plugins en el arranque.
  AudioPlayer? _player;
  Completer<void>? _finished;
  StreamSubscription<void>? _completionSubscription;
  int _revision = 0;
  bool _configured = false;
  double _gain = 0;
  static const double _targetGain = 0.9;

  Future<void> _fade(AudioPlayer player, double target, int revision) async {
    final start = _gain;
    for (var step = 1; step <= 4; step++) {
      if (revision != _revision) return;
      _gain = start + (target - start) * step / 4;
      await player.setVolume(_gain);
      await Future<void>.delayed(const Duration(milliseconds: 12));
    }
  }

  Future<void> _start(AudioPlayer player, Uint8List bytes, int revision) async {
    if (!_configured) {
      await player.setAudioContext(
        AudioContext(
          android: const AudioContextAndroid(
            contentType: AndroidContentType.speech,
            usageType: AndroidUsageType.media,
            audioFocus: AndroidAudioFocus.gain,
          ),
        ),
      );
      // Mantiene el reproductor preparado entre frases, sin liberar/recrear
      // el dispositivo de audio al terminar cada locución.
      await player.setReleaseMode(ReleaseMode.stop);
      _configured = true;
    }
    if (revision != _revision) return;
    // El WAV ya trae bordes suavizados: evitar cambios escalonados de ganancia
    // mientras empieza a sonar (pueden producir ruido en algunos emuladores).
    await player.setVolume(_targetGain);
    _gain = _targetGain;
    final isWav =
        bytes.length >= 12 &&
        bytes[0] == 82 &&
        bytes[1] == 73 &&
        bytes[2] == 70 &&
        bytes[3] == 70;
    await player.setSource(
      BytesSource(bytes, mimeType: isWav ? 'audio/wav' : 'audio/mpeg'),
    );
    if (revision != _revision) return;
    await player.resume();
  }

  @override
  Future<void> play(Uint8List bytes) async {
    final revision = ++_revision;
    final player = _player ??= AudioPlayer();
    final finished = Completer<void>();
    _finished = finished;
    await _completionSubscription?.cancel();
    if (revision != _revision) return;
    _completionSubscription = player.onPlayerComplete.listen(
      (_) {
        if (!finished.isCompleted) finished.complete();
      },
      onError: (Object error, StackTrace stack) {
        if (!finished.isCompleted) finished.completeError(error, stack);
      },
    );
    try {
      await Future.wait([
        _start(player, bytes, revision),
        finished.future,
      ], eagerError: true);
    } finally {
      if (identical(_finished, finished)) {
        _finished = null;
        await _completionSubscription?.cancel();
        _completionSubscription = null;
      }
    }
  }

  @override
  Future<void> stop() async {
    final revision = ++_revision;
    final finished = _finished;
    final player = _player;
    if (player != null) {
      if (player.state == PlayerState.playing) {
        // Evita un salto brusco de la onda al repetir o salir de la pantalla.
        await _fade(player, 0, revision);
      }
      if (revision == _revision) await player.stop();
    }
    if (finished != null && !finished.isCompleted) finished.complete();
  }

  @override
  Future<void> dispose() async {
    await stop();
    await _completionSubscription?.cancel();
    await _player?.dispose();
    _player = null;
    _configured = false;
  }
}
