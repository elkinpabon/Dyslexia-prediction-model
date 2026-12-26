import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';

import 'package:dyslexia_app/data/services/audio/audio_service.dart';
import 'package:dyslexia_app/data/services/audio/instruction_speech_client.dart';
import 'package:dyslexia_app/data/services/audio/speech_playback.dart';
import 'package:dyslexia_app/data/services/auth/mobile_api_client.dart';
import 'package:dyslexia_app/data/services/auth/secure_session_store.dart';
import 'package:dyslexia_app/features/screening/models/screening_phase.dart';

class _Tokens implements SessionTokenStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String next) async {
    value = next;
  }

  @override
  Future<void> clear() async {
    value = null;
  }
}

/// Prueba nativa y facturable si la frase no está en caché. Cuenta aislada.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Lumi: descarga única, reproducción completa, repetición y cancelación',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(child: Text('Verificando reproducción de voz')),
          ),
        ),
      );
      await tester.runAsync(() async {
        final client = http.Client();
        final api = MobileApiClient.forTesting(
          client: client,
          store: _Tokens(),
        );
        final stamp = DateTime.now().microsecondsSinceEpoch;
        final password = 'PruebaAudio${stamp}Aa!';
        final username = 'audio_test_$stamp';
        final data = Map<String, dynamic>.from(
          await api.publicJson('POST', '/auth/register', {
                'username': username,
                'email': '$username@example.test',
                'name': 'Prueba temporal de voz',
                'age': 30,
                'password': password,
              })
              as Map,
        );
        await api.acceptSession(data);
        final speech = InstructionSpeechClient(authenticatedClient: api);
        final playback = InstructionSpeechPlayback();
        try {
          final phrase = ScreeningPhases.all.first.introVoice;
          final watch = Stopwatch()..start();
          final bytes = await speech.synthesize(phrase, speed: 0.9);
          final coldMs = watch.elapsedMilliseconds;
          watch.reset();
          final cached = await speech.synthesize(phrase, speed: 0.9);
          final cachedMs = watch.elapsedMilliseconds;
          expect(identical(bytes, cached), isTrue);
          // Frase grabada en MP3, o WAV si se generó al pedirla.
          expect({'ID3', 'RIF'}, contains(String.fromCharCodes(bytes.take(3))));
          debugPrint(
            'VOZ: descarga inicial=${coldMs}ms, repetición local=${cachedMs}ms, bytes=${bytes.length}',
          );
          for (var i = 0; i < 2; i++) {
            watch.reset();
            await playback.play(bytes).timeout(const Duration(seconds: 45));
            expect(watch.elapsedMilliseconds, greaterThan(1000));
            debugPrint(
              'VOZ: reproducción completa ${i + 1} en ${watch.elapsedMilliseconds}ms',
            );
          }
          final audio = AudioService.withDependencies(
            speechClient: speech,
            playback: playback,
          );
          final first = audio.speak(phrase);
          final duplicate = audio.speak(phrase);
          expect(identical(first, duplicate), isTrue);
          await Future<void>.delayed(const Duration(milliseconds: 700));
          final stopping = Stopwatch()..start();
          await audio.stopSpeaking();
          await first;
          debugPrint(
            'VOZ: cancelación confirmada en ${stopping.elapsedMilliseconds}ms',
          );
        } finally {
          await playback.dispose();
          await api.json('DELETE', '/auth/me');
          await api.clearSession();
          client.close();
        }
      });
    },
  );
}
