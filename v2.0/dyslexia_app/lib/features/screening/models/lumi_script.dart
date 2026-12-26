import 'screening_phase.dart';
import 'screening_task_bank.dart';

/// Todo lo que Lumi dice durante el cribado.
///
/// Ninguna frase nombra la respuesta ni lee el estímulo escrito: una pista
/// hablada cambiaría lo que mide la tarea. Tampoco dice si se acertó.
abstract final class LumiScript {
  static const String greeting =
      '¡Hola! Soy Lumi, y hoy vamos a viajar por siete paradas llenas de '
      'letras, sonidos y palabras. Yo te explico cada una. '
      'No hay prisa: haz lo que puedas. ¿Vamos?';

  static const String memoryTurn = '¡Ahora te toca a ti! En el mismo orden.';

  static const Map<ScreeningPhase, List<String>> _prompts = {
    ScreeningPhase.visual: [
      'Busca una letra igual a esta.',
      '¿Dónde hay una letra igual a esta?',
      'Mira bien y toca la letra igual.',
    ],
    ScreeningPhase.auditory: [
      'Escucha y toca la letra que suena.',
      'Abre bien los oídos. ¿Qué letra es?',
      'Escucha con atención esta letra.',
    ],
    ScreeningPhase.memory: [
      'Mira bien el tren y recuerda sus letras.',
      '¡Atención! Recuerda estas letras.',
      'Mira bien y guarda el orden en tu memoria.',
    ],
    ScreeningPhase.dictation: [
      'Escucha esta palabra. ¿Cómo se escribe?',
      'Escucha y toca la palabra bien escrita.',
      'Atención a esta palabra.',
    ],
    ScreeningPhase.speed: [
      'Lee la frase. ¿Está bien escrita?',
      'Detective, lee con calma. ¿Hay algún error?',
    ],
    ScreeningPhase.wrongLetter: [
      'Una letra se coló en la palabra. ¿Cuál es?',
      '¿Qué letra no debería estar aquí?',
    ],
    ScreeningPhase.completeWord: [
      '¿Qué letra se perdió?',
      'Toca la letra que falta.',
    ],
  };

  /// Frase para la presentación número [turn]. Rota igual en una tarea nueva
  /// que en un reintento, para no delatar si la respuesta fue correcta.
  static String prompt(ScreeningPhase phase, int turn) {
    final options = _prompts[phase]!;
    return options[turn % options.length];
  }

  static List<String> prompts(ScreeningPhase phase) => _prompts[phase]!;

  /// Frases del cribado, grabadas dentro de la app.
  static Set<String> get allPhrases => {
    greeting,
    memoryTurn,
    for (final phase in ScreeningPhases.all) ...[
      phase.introVoice,
      phase.helpText,
      ...prompts(phase.phase),
    ],
  };

  /// Letras y palabras de dictado, grabadas en el servidor.
  static Set<String> get allStimuli => {
    ...ScreeningTaskBank.spanishAlphabet,
    for (final task in ScreeningTaskBank.auditoryTasks) task['sound'] as String,
    for (final task in ScreeningTaskBank.dictationWords)
      task['audio'] as String,
  };
}
