import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Fases (tipos de actividad) del test de cribado, en orden de aparición.
enum ScreeningPhase {
  visual,
  auditory,
  memory,
  dictation,
  speed,
  wrongLetter,
  completeWord,
}

/// Configuración completa de una fase: rango de tareas, identidad visual
/// y textos de instrucciones (título, detalle y locución TTS).
class ScreeningPhaseConfig {
  final ScreeningPhase phase;

  /// Identificador usado por los modales/flujo (`visual_discrimination`…).
  final String activityType;

  /// Identificador corto de categoría (compatibilidad con métricas viejas).
  final String taskType;

  /// Nombre visible en la UI.
  final String label;

  /// Lo que dice Lumi al pedirle ayuda.
  final String helpText;

  final IconData icon;
  final Color accent;

  /// Índice (0-based) de la primera mini-tarea de la fase.
  final int firstTask;

  /// Cantidad de mini-tareas de la fase.
  final int taskCount;

  /// Textos del modal de instrucciones (se muestran al iniciar la fase).
  final String introTitle;
  final String introDetail;
  final String introVoice;

  const ScreeningPhaseConfig({
    required this.phase,
    required this.activityType,
    required this.taskType,
    required this.label,
    required this.helpText,
    required this.icon,
    required this.accent,
    required this.firstTask,
    required this.taskCount,
    required this.introTitle,
    required this.introDetail,
    required this.introVoice,
  });
}

/// Definición de las 32 mini-tareas agrupadas en 7 fases.
///
/// El total es EXACTAMENTE 32 porque ese es el contrato de entrada del modelo
/// ML: la API rechaza pruebas incompletas o con rondas excedentes.
/// Las 7 fases se mantienen para cubrir todos los constructos del cribado:
/// 0-4 visual, 5-9 auditivo, 10-14 memoria, 15-19 dictado,
/// 20-23 velocidad, 24-27 letra intrusa, 28-31 completar palabra.
abstract final class ScreeningPhases {
  static const int totalTasks = 32;

  static const List<ScreeningPhaseConfig> all = [
    ScreeningPhaseConfig(
      phase: ScreeningPhase.visual,
      activityType: 'visual_discrimination',
      taskType: 'visual',
      label: 'Discriminación visual',
      helpText:
          'Mira la letra que está junto a mí y busca otra igual entre todas. '
          'Fíjate bien, porque algunas se parecen mucho.',
      icon: Icons.remove_red_eye_rounded,
      accent: AppColors.activityVisual,
      firstTask: 0,
      taskCount: 5,
      introTitle: 'Ojos de lince',
      introDetail:
          'Vas a ver muchas letras que se parecen. Yo te muestro una, '
          'y tú buscas otra igual. Cuando la encuentres, ¡tócala! '
          'Mira con calma, no hay prisa.',
      introVoice:
          'Vas a ver muchas letras que se parecen. Yo te muestro una, '
          'y tú buscas otra igual. Cuando la encuentres, ¡tócala! '
          'Mira con calma, no hay prisa.',
    ),
    ScreeningPhaseConfig(
      phase: ScreeningPhase.auditory,
      activityType: 'auditory',
      taskType: 'auditory',
      label: 'Sonidos y letras',
      helpText:
          'Toca el altavoz para escuchar otra vez. '
          'Después, toca la letra que suena así.',
      icon: Icons.hearing_rounded,
      accent: AppColors.activitySoundLetter,
      firstTask: 5,
      taskCount: 5,
      introTitle: 'Oídos atentos',
      introDetail:
          'Yo voy a decir una letra, y tú vas a escuchar con atención. '
          'Después, toca la letra que escuchaste. '
          'Si quieres oírla otra vez, toca el altavoz.',
      introVoice:
          'Yo voy a decir una letra, y tú vas a escuchar con atención. '
          'Después, toca la letra que escuchaste. '
          'Si quieres oírla otra vez, toca el altavoz.',
    ),
    ScreeningPhaseConfig(
      phase: ScreeningPhase.memory,
      activityType: 'memory_sequential',
      taskType: 'memory',
      label: 'Memoria secuencial',
      helpText:
          'Toca las letras en el mismo orden en que las trajo el tren. '
          'Empieza por la primera.',
      icon: Icons.psychology_rounded,
      accent: AppColors.activityMemory,
      firstTask: 10,
      taskCount: 5,
      introTitle: 'El tren de las letras',
      introDetail:
          '¡Aquí viene el tren de las letras! Cada vagón trae una. '
          'Recuerda en qué orden aparecen y, después, '
          'toca las letras en ese mismo orden.',
      introVoice:
          '¡Aquí viene el tren de las letras! Cada vagón trae una. '
          'Recuerda en qué orden aparecen y, después, '
          'toca las letras en ese mismo orden.',
    ),
    ScreeningPhaseConfig(
      phase: ScreeningPhase.dictation,
      activityType: 'dictation',
      taskType: 'dictation',
      label: 'Dictado',
      helpText:
          'Toca el altavoz para escuchar otra vez la palabra. '
          'Después, toca la que está bien escrita.',
      icon: Icons.edit_note_rounded,
      accent: AppColors.activityDictation,
      firstTask: 15,
      taskCount: 5,
      introTitle: 'Palabras que suenan',
      introDetail:
          'Yo digo una palabra, y tú la escuchas con atención. '
          'Después verás cuatro maneras de escribirla. '
          'Toca la que está bien escrita. '
          'Si quieres oírla otra vez, toca el altavoz.',
      introVoice:
          'Yo digo una palabra, y tú la escuchas con atención. '
          'Después verás cuatro maneras de escribirla. '
          'Toca la que está bien escrita. '
          'Si quieres oírla otra vez, toca el altavoz.',
    ),
    ScreeningPhaseConfig(
      phase: ScreeningPhase.speed,
      activityType: 'speed_grammar',
      taskType: 'speed',
      label: 'Velocidad y gramática',
      helpText:
          'Lee la frase despacio, palabra por palabra. '
          'Si todo está bien escrito, toca está bien. Si no, toca tiene un error.',
      icon: Icons.speed_rounded,
      accent: AppColors.accent,
      firstTask: 20,
      taskCount: 4,
      introTitle: 'Detectives de frases',
      introDetail:
          '¡Hoy somos detectives! Lee cada frase con calma '
          'y descubre si está bien escrita. '
          'Toca el botón que dice está bien, o el que dice tiene un error.',
      introVoice:
          '¡Hoy somos detectives! Lee cada frase con calma '
          'y descubre si está bien escrita. '
          'Toca el botón que dice está bien, o el que dice tiene un error.',
    ),
    ScreeningPhaseConfig(
      phase: ScreeningPhase.wrongLetter,
      activityType: 'identify_wrong_letter',
      taskType: 'identify_wrong_letter',
      label: 'Letra intrusa',
      helpText:
          'En esta palabra hay una letra de más. '
          'Lee la palabra despacio y toca la letra que sobra.',
      icon: Icons.search_rounded,
      accent: AppColors.activitySpelling,
      firstTask: 24,
      taskCount: 4,
      introTitle: 'La letra intrusa',
      introDetail:
          'Una letra traviesa se metió en la palabra, '
          'y no debería estar ahí. '
          'Búscala con atención y tócala.',
      introVoice:
          'Una letra traviesa se metió en la palabra, '
          'y no debería estar ahí. '
          'Búscala con atención y tócala.',
    ),
    ScreeningPhaseConfig(
      phase: ScreeningPhase.completeWord,
      activityType: 'complete_word',
      taskType: 'complete_word',
      label: 'Completar palabra',
      helpText:
          'Lee la palabra y piensa qué letra va en el espacio vacío. '
          'Después, tócala.',
      icon: Icons.auto_fix_high_rounded,
      accent: AppColors.secondary,
      firstTask: 28,
      taskCount: 4,
      introTitle: 'La letra perdida',
      introDetail:
          '¡Oh, no! A la palabra se le perdió una letra. '
          'Mira las opciones con calma. '
          'Toca la letra que falta y la palabra quedará completa.',
      introVoice:
          '¡Oh, no! A la palabra se le perdió una letra. '
          'Mira las opciones con calma. '
          'Toca la letra que falta y la palabra quedará completa.',
    ),
  ];

  /// Fase a la que pertenece la mini-tarea [task] (0-based).
  static ScreeningPhaseConfig forTask(int task) {
    for (final config in all) {
      if (task < config.firstTask + config.taskCount) return config;
    }
    return all.last;
  }

  static ScreeningPhaseConfig of(ScreeningPhase phase) =>
      all.firstWhere((c) => c.phase == phase);
}
