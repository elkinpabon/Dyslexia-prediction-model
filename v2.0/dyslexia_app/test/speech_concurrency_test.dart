import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:dyslexia_app/data/services/api_exception.dart';
import 'package:dyslexia_app/data/services/audio/audio_service.dart';
import 'package:dyslexia_app/data/services/audio/instruction_speech_client.dart';
import 'package:dyslexia_app/data/services/audio/speech_audio_driver.dart';
import 'package:dyslexia_app/data/services/audio/speech_playback.dart';

class _Playback implements SpeechPlayback {
  final played = <Uint8List>[];
  Completer<void>? finished;
  int stops = 0;
  @override
  Future<void> play(Uint8List bytes) {
    played.add(bytes);
    finished = Completer<void>();
    return finished!.future;
  }

  @override
  Future<void> stop() async {
    stops++;
    if (finished != null && !finished!.isCompleted) finished!.complete();
  }

  @override
  Future<void> dispose() => stop();
}

class _Driver implements SpeechAudioDriver {
  final events = StreamController<void>.broadcast(sync: true);
  final started = Completer<void>();
  Completer<void>? holdFirst;
  final resumed = <int>[];
  int loaded = 0;
  bool failFirst = false;
  bool disposed = false;
  @override
  Stream<void> get completed => events.stream;
  @override
  Future<void> configure() async {}
  @override
  Future<void> load(Uint8List bytes) async {
    loaded = bytes.first;
    if (!started.isCompleted) started.complete();
    if (bytes.first == 1) {
      if (failFirst) throw StateError('decoder failed');
      await holdFirst?.future;
    }
  }

  @override
  Future<void> resume() async {
    resumed.add(loaded);
  }

  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async {
    disposed = true;
    await events.close();
  }
}

http.Response mp3() =>
    http.Response('ID3audio', 200, headers: {'content-type': 'audio/mpeg'});

void main() {
  test(
    'precargar y repetir reutiliza una descarga, incluso si llega simultáneamente',
    () async {
      var calls = 0;
      final pending = Completer<http.Response>();
      final speech = InstructionSpeechClient(
        client: MockClient((_) {
          calls++;
          return pending.future;
        }),
      );
      final first = speech.synthesize('La misma instrucción', speed: 0.9);
      final second = speech.synthesize('La misma instrucción', speed: 0.9);
      pending.complete(mp3());
      expect(await first, await second);
      await speech.synthesize('La misma instrucción', speed: 0.9);
      expect(calls, 1);
    },
  );

  test(
    'pulsar Escuchar varias veces no reinicia ni corta la frase activa',
    () async {
      final playback = _Playback();
      final audio = AudioService.withDependencies(
        speechClient: InstructionSpeechClient(
          client: MockClient((_) async => mp3()),
        ),
        playback: playback,
      );
      final first = audio.speak('Escucha con atención.');
      final second = audio.speak('Escucha con atención.');
      expect(identical(first, second), isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(playback.played, hasLength(1));
      expect(playback.stops, 1);
      playback.finished!.complete();
      await Future.wait([first, second]);
    },
  );

  test('cancelar libera la espera sin aguardar una descarga lenta', () async {
    final pending = Completer<http.Response>();
    final audio = AudioService.withDependencies(
      speechClient: InstructionSpeechClient(
        client: MockClient((_) => pending.future),
      ),
      playback: _Playback(),
    );
    final speaking = audio.speak('Pendiente');
    await Future<void>.delayed(Duration.zero);
    await audio.stopSpeaking();
    await speaking.timeout(const Duration(milliseconds: 100));
    pending.complete(mp3());
    await Future<void>.delayed(Duration.zero);
  });

  test(
    'cerrar un modal anterior no detiene la voz de la pantalla siguiente',
    () async {
      final playback = _Playback();
      final audio = AudioService.withDependencies(
        speechClient: InstructionSpeechClient(
          client: MockClient((_) async => mp3()),
        ),
        playback: playback,
      );
      final oldOwner = Object();
      final previous = audio.speak('Anterior', owner: oldOwner);
      await Future<void>.delayed(Duration.zero);
      await audio.stopSpeaking(owner: oldOwner);
      await previous;
      final current = audio.speak('Actual', owner: Object());
      await Future<void>.delayed(Duration.zero);
      final stops = playback.stops;
      await audio.stopSpeaking(owner: oldOwner);
      expect(playback.stops, stops);
      expect(playback.finished!.isCompleted, isFalse);
      playback.finished!.complete();
      await current;
    },
  );

  test('un WAV incompleto nunca se guarda en caché', () async {
    var calls = 0;
    final speech = InstructionSpeechClient(
      client: MockClient((_) async {
        calls++;
        return http.Response.bytes(
          [82, 73, 70, 70],
          200,
          headers: {'content-type': 'audio/wav'},
        );
      }),
    );
    for (var i = 0; i < 2; i++) {
      await expectLater(
        speech.synthesize('Hola', speed: 0.9),
        throwsA(isA<ApiException>()),
      );
    }
    expect(calls, 2);
  });

  test(
    'detener durante la preparación nunca deja arrancar la grabación cancelada',
    () async {
      final driver = _Driver()..holdFirst = Completer<void>();
      final playback = InstructionSpeechPlayback(driver: driver);
      final first = playback.play(Uint8List.fromList([1]));
      await driver.started.future;
      final stopping = playback.stop();
      final next = playback.play(Uint8List.fromList([2]));
      driver.holdFirst!.complete();
      await first;
      await stopping;
      await Future<void>.delayed(Duration.zero);
      expect(driver.resumed, [2]);
      driver.events.add(null);
      await next;
      await playback.dispose();
    },
  );

  test('un fallo del decodificador no bloquea la siguiente frase', () async {
    final driver = _Driver()..failFirst = true;
    final playback = InstructionSpeechPlayback(driver: driver);
    await expectLater(playback.play(Uint8List.fromList([1])), throwsStateError);
    final next = playback.play(Uint8List.fromList([2]));
    await Future<void>.delayed(Duration.zero);
    expect(driver.resumed, [2]);
    driver.events.add(null);
    await next;
    await playback.dispose();
  });

  test(
    'cerrar durante una carga libera esperas sin reproducciones tardías',
    () async {
      final driver = _Driver()..holdFirst = Completer<void>();
      final playback = InstructionSpeechPlayback(driver: driver);
      final playing = playback.play(Uint8List.fromList([1]));
      await driver.started.future;
      final disposing = playback.dispose();
      driver.holdFirst!.complete();
      await playing;
      await disposing;
      expect(driver.resumed, isEmpty);
      expect(driver.disposed, isTrue);
      await expectLater(
        playback.play(Uint8List.fromList([2])),
        throwsStateError,
      );
    },
  );
}
