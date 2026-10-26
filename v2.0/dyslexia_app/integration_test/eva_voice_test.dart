import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:dyslexia_app/data/services/audio/instruction_speech_client.dart';
import 'package:dyslexia_app/data/services/audio/speech_playback.dart';
import 'package:dyslexia_app/features/screening/models/screening_phase.dart';

/// Prueba real y facturable si la frase no está ya en caché del backend.
/// Ejecutar expresamente: flutter test integration_test/eva_voice_test.dart -d emulator-5554
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Android reproduce Katherine: frase corta e instrucción completa repetida',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(child: Text('Verificando voz de Katherine')),
          ),
        ),
      );
      final speech = InstructionSpeechClient();
      final playback = InstructionSpeechPlayback();
      addTearDown(playback.dispose);

      await tester.runAsync(() async {
        final phrases = [
          'Hola. Soy Katherine.',
          ScreeningPhases.all.first.introVoice,
          ScreeningPhases.all.first.introVoice,
        ];
        for (var attempt = 0; attempt < phrases.length; attempt++) {
          final audio = await speech.synthesize(phrases[attempt], speed: 0.95);
        expect(audio.length, greaterThan(1000));
        expect(String.fromCharCodes(audio.take(4)), 'RIFF');
          debugPrint(
            'VOZ: WAV descargado (${audio.length} bytes), intento ${attempt + 1}',
          );
          final watch = Stopwatch()..start();
          await playback.play(audio).timeout(const Duration(seconds: 45));
          expect(watch.elapsedMilliseconds, greaterThan(300));
          debugPrint(
            'VOZ: reproducción nativa completada en ${watch.elapsedMilliseconds} ms',
          );
        }
      });
    },
  );
}
