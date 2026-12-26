import '../sound_letter/logic/sequence_rounds_logic.dart';
import '../visual_discrimination/logic/visual_discrimination_logic.dart';

/// Todo lo que Lumi dice en los juegos.
///
/// Las frases son fijas porque van grabadas en la app. La ronda y el resultado
/// ya se ven en pantalla, así que no se dicen.
abstract final class GameScript {
  static const String visualInstructions =
      'Busca y toca todas las letras iguales a la letra que aparece como modelo. '
      'Mira con atención: algunas letras se parecen mucho. Jugarás 10 rondas.';
  static const String soundInstructions =
      'Escucha el sonido y toca la letra que le corresponde entre las opciones. '
      'Puedes volver a escuchar el sonido cuando lo necesites. Jugarás 10 rondas.';
  static const String memoryInstructions =
      'Observa las letras y los números que aparecen, y recuerda su orden. '
      'Cuando desaparezcan, toca los mismos elementos en el mismo orden. Jugarás 10 rondas.';
  static const String spellingInstructions =
      'Lee cada frase y toca las palabras que creas que están mal escritas. '
      'Cuando termines de elegir, envía tu respuesta. Jugarás 10 rondas.';
  static const String dictationInstructions =
      'Escucha la palabra y toca las letras para escribirla. '
      'Puedes borrar o escucharla de nuevo. Al terminar, toca Enviar. '
      'Jugarás 10 rondas.';

  static const String soundRound =
      'Escucha el sonido y toca la letra correcta.';
  static const String memoryRound = '¡Atención! Memoriza la secuencia.';
  static const String memoryTurn = 'Ahora repite la secuencia.';
  static const String spellingRound =
      'Lee con cuidado la frase, y toca todas las palabras que estén mal escritas.';
  static const String dictationRound = 'Escucha la palabra y escríbela.';

  static const String wellDone = '¡Muy bien! Terminaste la ronda.';
  static const String goodTry = '¡Buen intento! Terminaste la ronda.';
  static const String greatMemory = '¡Excelente memoria!';
  static const String excellent = '¡Excelente! Terminaste la ronda.';
  static const String almost = '¡Casi! Vamos con la siguiente.';
  static const String almostSpelling = '¡Casi! Mira cómo se escribe.';
  static const String finished =
      '¡Actividad completada! ¡Gracias por jugar conmigo!';

  /// El grupo de curvas parecidas incluye el número 5.
  static String visualRound(String target) => target == '5'
      ? 'Busca todos los números cinco. Toca cada uno que encuentres.'
      : 'Busca todas las letras $target. Toca cada una que encuentres.';
  static String soundRight(String letter) => '¡Correcto! Es la letra $letter';
  static String soundWrong(String letter) => '¡Casi! Era la letra $letter';

  static Set<String> get allPhrases => {
    visualInstructions,
    soundInstructions,
    memoryInstructions,
    spellingInstructions,
    dictationInstructions,
    soundRound,
    memoryRound,
    memoryTurn,
    spellingRound,
    dictationRound,
    wellDone,
    goodTry,
    greatMemory,
    excellent,
    almost,
    almostSpelling,
    finished,
    for (final group in VisualDiscriminationLogic.confusableGroups)
      for (final letter in group) visualRound(letter),
    for (final round in SequenceRoundsLogic.rounds) ...[
      soundRight(round.target),
      soundWrong(round.target),
    ],
  };
}
