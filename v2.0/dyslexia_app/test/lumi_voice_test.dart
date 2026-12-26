import 'dart:convert';
import 'dart:io';

import 'package:dyslexia_app/data/services/audio/bundled_voice.dart';
import 'package:dyslexia_app/data/services/audio/instruction_speech_client.dart';
import 'package:dyslexia_app/features/activities/dictation/logic/dictation_evaluator.dart';
import 'package:dyslexia_app/features/activities/shared/game_script.dart';
import 'package:dyslexia_app/features/activities/sound_letter/logic/sequence_rounds_logic.dart';
import 'package:dyslexia_app/features/screening/models/lumi_script.dart';
import 'package:dyslexia_app/features/screening/models/screening_phase.dart';
import 'package:dyslexia_app/features/screening/models/screening_task_bank.dart';
import 'package:flutter_test/flutter_test.dart';

/// Con esta variable, la prueba escribe las frases que debe grabar
/// `web/backend/scripts/generar_voces.py`.
const _export = 'LUMI_PHRASES_OUT';

void main() {
  // Las frases van dentro de la app; el dictado, en el servidor.
  final phrases = {...LumiScript.allPhrases, ...GameScript.allPhrases};
  final stimuli = {
    ...LumiScript.allStimuli,
    ...DictationEvaluator.words,
    for (final round in SequenceRoundsLogic.rounds) round.audio,
  };

  test('toda la voz de Lumi está grabada, y con una sola voz', () {
    final out = Platform.environment[_export];
    if (out != null) {
      File(out).writeAsStringSync(
        jsonEncode({'app': phrases.toList(), 'servidor': stimuli.toList()}),
      );
      return;
    }
    final voices = <Object?>{};
    void check(String library, Set<String> texts) {
      final index =
          jsonDecode(File('$library/index.json').readAsStringSync()) as Map;
      voices.add(index['voice_id']);
      final recorded = index['phrases'] as Map;
      for (final text in texts) {
        final file = recorded[BundledVoice.key(text)];
        expect(file, isNotNull, reason: 'sin grabar: $text');
        expect(File('$library/$file').existsSync(), isTrue, reason: '$file');
      }
    }

    check(BundledVoice.directory, phrases);
    check('../web/backend/app/voice_library', stimuli);
    expect(voices, hasLength(1));
  });

  testWidgets('las frases suenan sin conexión y el dictado va al servidor', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final voice = BundledVoice();
      final audio = await voice.find('  ${LumiScript.greeting} ');
      expect(audio, isNotNull);
      expect(await voice.find(LumiScript.greeting), same(audio));
      expect(
        await InstructionSpeechClient().synthesize(
          GameScript.finished,
          speed: 0.9,
        ),
        isNotEmpty,
      );
      expect(await voice.find('casa'), isNull);
      expect(await voice.find('b'), isNull);
    });
  });

  test('las frases caben en una sesión de estudiante', () {
    for (final phrase in {...phrases, ...stimuli}) {
      expect(phrase.length, lessThanOrEqualTo(400), reason: phrase);
    }
  });

  test('Lumi guía las siete fases sin dar pistas de la respuesta', () {
    for (final phase in ScreeningPhases.all) {
      final prompts = LumiScript.prompts(phase.phase);
      expect(prompts.length, greaterThan(1), reason: phase.label);
      for (final text in [...prompts, phase.helpText, phase.introVoice]) {
        for (final word in [
          'correcto',
          'incorrecto',
          'fallaste',
          'muy bien',
          for (final task in ScreeningTaskBank.completeWordTasks)
            task['correct'] as String,
          for (final task in ScreeningTaskBank.wrongLetterTasks)
            task['correct'] as String,
        ]) {
          expect(text.toLowerCase(), isNot(contains(word)), reason: text);
        }
      }
    }
  });
}
