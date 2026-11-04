import 'dart:async';
import 'dart:typed_data';

import 'speech_audio_driver.dart';

abstract class SpeechPlayback {
  Future<void> play(Uint8List bytes);
  Future<void> stop();
  Future<void> dispose();
}

class InstructionSpeechPlayback implements SpeechPlayback {
  InstructionSpeechPlayback({SpeechAudioDriver? driver})
    : _driver = driver ?? NativeSpeechAudioDriver();
  final SpeechAudioDriver _driver;
  Future<void> _commands = Future.value();
  StreamSubscription<void>? _completion;
  Completer<void>? _finished;
  int _revision = 0;
  bool _disposed = false;

  Future<void> _command(Future<void> Function() action) {
    final work = _commands.then((_) => action());
    _commands = work.catchError((Object _) {});
    return work;
  }

  void _finish(Completer<void>? finished) {
    if (finished != null && !finished.isCompleted) finished.complete();
  }

  @override
  Future<void> play(Uint8List bytes) {
    if (_disposed) {
      return Future.error(StateError('El reproductor está cerrado.'));
    }
    final revision = ++_revision;
    final previous = _finished;
    final finished = Completer<void>();
    _finished = finished;
    final start = _command(() async {
      await _completion?.cancel();
      _completion = null;
      await _driver.stop();
      _finish(previous);
      if (revision != _revision) {
        _finish(finished);
        return;
      }
      await _driver.configure();
      if (revision != _revision) {
        _finish(finished);
        return;
      }
      await _driver.load(bytes);
      if (revision != _revision) {
        _finish(finished);
        return;
      }
      _completion = _driver.completed.listen(
        (_) {
          if (revision == _revision) _finish(finished);
        },
        onError: (Object error, StackTrace stack) {
          if (revision == _revision && !finished.isCompleted) {
            finished.completeError(error, stack);
          }
        },
      );
      await _driver.resume();
    });
    unawaited(
      start.catchError((Object error, StackTrace stack) {
        _finish(previous);
        if (!finished.isCompleted) finished.completeError(error, stack);
      }),
    );
    return finished.future;
  }

  @override
  Future<void> stop() {
    if (_disposed) return Future.value();
    ++_revision;
    final finished = _finished;
    _finished = null;
    return _command(() async {
      try {
        await _completion?.cancel();
        _completion = null;
        await _driver.stop();
      } finally {
        _finish(finished);
      }
    });
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    ++_revision;
    _disposed = true;
    final finished = _finished;
    _finished = null;
    await _command(() async {
      try {
        await _completion?.cancel();
        _completion = null;
        await _driver.stop();
        await _driver.dispose();
      } finally {
        _finish(finished);
      }
    });
  }
}
