import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:dyslexia_app/core/constants/app_constants.dart';
import 'package:dyslexia_app/data/services/api_service.dart';
import 'package:dyslexia_app/data/services/audio/audio_service.dart';
import 'package:dyslexia_app/data/services/audio/instruction_speech_client.dart';
import 'package:dyslexia_app/data/services/audio/speech_playback.dart';

class _Playback implements SpeechPlayback {
  final played = <Uint8List>[];
  Completer<void>? finished;

  @override
  Future<void> play(Uint8List bytes) {
    played.add(bytes);
    finished = Completer<void>();
    return finished!.future;
  }

  @override
  Future<void> stop() async {
    if (finished != null && !finished!.isCompleted) finished!.complete();
  }

  @override
  Future<void> dispose() => stop();
}

http.Response mp3([String value = 'ID3audio']) =>
    http.Response(value, 200, headers: {'content-type': 'audio/mpeg'});

void main() {
  setUp(() => AudioService.lastError.value = null);
  test('acepta audio WAV sin comprimir desde el backend', () async {
    final speech = InstructionSpeechClient(
      client: MockClient(
        (_) async => http.Response.bytes(
          [
            82,
            73,
            70,
            70,
            36,
            0,
            0,
            0,
            87,
            65,
            86,
            69,
            102,
            109,
            116,
            32,
            16,
            0,
            0,
            0,
            1,
            0,
            1,
            0,
            192,
            93,
            0,
            0,
            128,
            187,
            0,
            0,
            2,
            0,
            16,
            0,
            100,
            97,
            116,
            97,
            0,
            0,
            0,
            0,
          ],
          200,
          headers: {'content-type': 'audio/wav'},
        ),
      ),
    );
    expect(await speech.synthesize('Hola', speed: 0.9), hasLength(44));
  });
  test('solicita Eva al backend sin exponer una clave de ElevenLabs', () async {
    final speech = InstructionSpeechClient(
      client: MockClient((request) async {
        expect(request.url.path, endsWith('/api/speech/synthesize'));
        expect(request.headers['X-Api-Key'], AppConstants.apiKey);
        expect(
          request.headers.keys.any((key) => key.contains('eleven')),
          isFalse,
        );
        expect(jsonDecode(request.body), {'text': 'Hola', 'speed': 0.95});
        return mp3();
      }),
    );
    expect(await speech.synthesize('Hola', speed: 0.95), isNotEmpty);
  });

  test(
    'muestra el bloqueo del plan en vez de un error genérico de conexión',
    () async {
      final audio = AudioService.withDependencies(
        speechClient: InstructionSpeechClient(
          client: MockClient(
            (_) async => http.Response(
              jsonEncode({
                'message': 'La voz Eva requiere una suscripción de pago.',
                'error_code': 'VOICE_PLAN_REQUIRED',
              }),
              402,
              headers: {'content-type': 'application/json'},
            ),
          ),
        ),
        playback: _Playback(),
      );
      await audio.speak('Hola');
      expect(
        AudioService.lastError.value,
        'La voz Eva requiere una suscripción de pago.',
      );
    },
  );

  test('rechaza JSON, audio vacío y respuestas de error', () async {
    for (final response in [
      http.Response('{}', 200),
      mp3(''),
      http.Response('{}', 503),
    ]) {
      final speech = InstructionSpeechClient(
        client: MockClient((_) async => response),
      );
      await expectLater(
        speech.synthesize('Hola', speed: 0.95),
        throwsA(isA<ApiException>()),
      );
    }
  });

  test(
    'speak espera a que termine Eva antes de continuar la actividad',
    () async {
      final playback = _Playback();
      final audio = AudioService.withDependencies(
        speechClient: InstructionSpeechClient(
          client: MockClient((_) async => mp3()),
        ),
        playback: playback,
      );
      var completed = false;
      final speaking = audio
          .speak('Escucha con atención.')
          .then((_) => completed = true);
      await Future<void>.delayed(Duration.zero);
      expect(playback.played, hasLength(1));
      expect(completed, isFalse);
      playback.finished!.complete();
      await speaking;
      expect(completed, isTrue);
    },
  );

  test('salir de la pantalla impide reproducir respuestas tardías', () async {
    final response = Completer<http.Response>();
    final playback = _Playback();
    final audio = AudioService.withDependencies(
      speechClient: InstructionSpeechClient(
        client: MockClient((_) => response.future),
      ),
      playback: playback,
    );
    final speaking = audio.speak('Instrucción anterior');
    await Future<void>.delayed(Duration.zero);
    await audio.stopSpeaking();
    response.complete(mp3());
    await speaking;
    expect(playback.played, isEmpty);
  });

  test('repetir una instrucción reemplaza el audio pendiente', () async {
    final first = Completer<http.Response>();
    final playback = _Playback();
    var calls = 0;
    final audio = AudioService.withDependencies(
      speechClient: InstructionSpeechClient(
        client: MockClient((_) {
          return ++calls == 1 ? first.future : Future.value(mp3('ID3nuevo'));
        }),
      ),
      playback: playback,
    );
    final previous = audio.speak('Anterior');
    await Future<void>.delayed(Duration.zero);
    final current = audio.speak('Actual');
    await Future<void>.delayed(Duration.zero);
    first.complete(mp3('ID3anterior'));
    await previous;
    expect(playback.played.map(utf8.decode), ['ID3nuevo']);
    await audio.stopSpeaking();
    await current;
  });

  test('dictado lento conserva la velocidad dentro del rango de Eva', () async {
    final playback = _Playback();
    final audio = AudioService.withDependencies(
      speechClient: InstructionSpeechClient(
        client: MockClient((request) async {
          expect(jsonDecode(request.body)['speed'], 0.7);
          return mp3();
        }),
      ),
      playback: playback,
    );
    final speaking = audio.speak('Casa', rate: 0.3, pitch: 1.2);
    await Future<void>.delayed(Duration.zero);
    playback.finished!.complete();
    await speaking;
  });
}
