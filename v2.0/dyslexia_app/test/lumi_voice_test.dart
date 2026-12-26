import 'dart:convert';
import 'dart:io';

import 'package:dyslexia_app/features/activities/dictation/logic/dictation_evaluator.dart';
import 'package:dyslexia_app/features/activities/sound_letter/logic/sequence_rounds_logic.dart';
import 'package:dyslexia_app/features/screening/models/lumi_script.dart';
import 'package:dyslexia_app/features/screening/models/screening_phase.dart';
import 'package:dyslexia_app/features/screening/models/screening_task_bank.dart';
import 'package:flutter_test/flutter_test.dart';

/// Con esta variable, la prueba escribe las frases que debe grabar
/// `web/backend/scripts/generar_voces.py`.
const _export = 'LUMI_PHRASES_OUT';

void main() {
  final phrases = {
    ...LumiScript.allPhrases,
    ...DictationEvaluator.words,
    for (final round in SequenceRoundsLogic.rounds) round.audio,
  };

  test('todas las frases fijas de Lumi están grabadas en el servidor', () {
    final out = Platform.environment[_export];
    if (out != null) {
      File(out).writeAsStringSync(jsonEncode(phrases.toList()));
      return;
    }
    const library = '../web/backend/app/voice_library';
    final index =
        jsonDecode(File('$library/index.json').readAsStringSync()) as Map;
    final recorded = index['phrases'] as Map;
    for (final phrase in phrases) {
      final file = recorded[phrase.toLowerCase()];
      expect(file, isNotNull, reason: 'sin grabar: $phrase');
      expect(File('$library/$file').existsSync(), isTrue, reason: '$file');
    }
  });

  test('las frases caben en una sesión de estudiante', () {
    for (final phrase in phrases) {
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
