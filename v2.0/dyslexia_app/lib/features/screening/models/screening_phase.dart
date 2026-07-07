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

  /// Etiqueta corta para el chip del HUD.
  final String hudLabel;

  /// Texto de ayuda contextual (botón "Ayuda").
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
    required this.hudLabel,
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
/// El total es EXACTAMENTE 32 porque el modelo ML consume como máximo 32
/// rondas (dataset Dytective): con más tareas, el backend descartaría el
/// excedente y parte del esfuerzo del niño no contaría para la predicción.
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
      hudLabel: 'VISUAL',
      helpText: 'Discriminación visual de letras similares',
      icon: Icons.remove_red_eye_rounded,
      accent: AppColors.activityVisual,
      firstTask: 0,
      taskCount: 5,
      introTitle: 'Discriminación Visual - Nivel 1',
      introDetail:
          'Vas a ver dos imágenes. Necesitas encontrar qué es diferente entre ellas. '
          'Toca la diferencia que veas. No hay límite de tiempo, así que observa con cuidado.',
      introVoice:
          'Vas a ver dos imágenes. Necesitas encontrar qué es diferente entre ellas. '
          'Toca la diferencia que veas. No hay límite de tiempo, así que observa con cuidado.',
    ),
    ScreeningPhaseConfig(
      phase: ScreeningPhase.auditory,
      activityType: 'auditory',
      taskType: 'auditory',
      label: 'Sonidos y letras',
      hudLabel: 'AUDITIVO',
      helpText: 'Correspondencia sonido-letra',
      icon: Icons.hearing_rounded,
      accent: AppColors.activitySoundLetter,
      firstTask: 5,
      taskCount: 5,
      introTitle: 'Tareas Auditivas - Nivel 1',
      introDetail:
          'Vas a escuchar una palabra o sonido. Después, escucharás varias opciones. '
          'Debes seleccionar cuál de las opciones es igual a lo que escuchaste primero.',
      introVoice:
          'Vas a escuchar una palabra o sonido. Después, escucharás varias opciones. '
          'Debes seleccionar cuál de las opciones es igual a lo que escuchaste primero.',
    ),
    ScreeningPhaseConfig(
      phase: ScreeningPhase.memory,
      activityType: 'memory_sequential',
      taskType: 'memory',
      label: 'Memoria secuencial',
      hudLabel: 'MEMORIA',
      helpText: 'Memoria secuencial de letras',
      icon: Icons.psychology_rounded,
      accent: AppColors.activityMemory,
      firstTask: 10,
      taskCount: 5,
      introTitle: 'Memoria Secuencial - Nivel 1',
      introDetail:
          'Vas a ver una serie de números en orden. Tienes que recordar ese orden. '
          'Después, debes tocar los números en el mismo orden que los viste.',
      introVoice:
          'Vas a ver una serie de números en orden. Tienes que recordar ese orden. '
          'Después, debes tocar los números en el mismo orden que los viste.',
    ),
    ScreeningPhaseConfig(
      phase: ScreeningPhase.dictation,
      activityType: 'dictation',
      taskType: 'dictation',
      label: 'Dictado',
      hudLabel: 'DICTADO',
      helpText: 'Reconocimiento ortográfico',
      icon: Icons.edit_note_rounded,
      accent: AppColors.activityDictation,
      firstTask: 15,
      taskCount: 5,
      introTitle: 'Dictado - Nivel 1',
      introDetail:
          'Escucharás una palabra. Luego debes escribirla en el teclado lo mejor que puedas. '
          'No te preocupes si cometes errores, solo intenta escribir lo que escuchaste.',
      introVoice:
          'Escucharás una palabra. Luego debes escribirla en el teclado lo mejor que puedas. '
          'No te preocupes si cometes errores, solo intenta escribir lo que escuchaste.',
    ),
    ScreeningPhaseConfig(
      phase: ScreeningPhase.speed,
      activityType: 'speed_grammar',
      taskType: 'speed',
      label: 'Velocidad y gramática',
      hudLabel: 'VELOCIDAD',
      helpText: 'Detección de errores gramaticales',
      icon: Icons.speed_rounded,
      accent: AppColors.accent,
      firstTask: 20,
      taskCount: 4,
      introTitle: 'Velocidad y Gramática - Nivel 1',
      introDetail:
          'Vas a ver palabras que aparecerán rápidamente. Necesitas leerlas lo más rápido que puedas. '
          'Toca cada palabra después de leerla.',
      introVoice:
          'Vas a ver palabras que aparecerán rápidamente. Necesitas leerlas lo más rápido que puedas. '
          'Toca cada palabra después de leerla.',
    ),
    ScreeningPhaseConfig(
      phase: ScreeningPhase.wrongLetter,
      activityType: 'identify_wrong_letter',
      taskType: 'identify_wrong_letter',
      label: 'Letra intrusa',
      hudLabel: 'IDENTIFICAR',
      helpText: 'Identificar letra intrusa en la palabra',
      icon: Icons.search_rounded,
      accent: AppColors.activitySpelling,
      firstTask: 24,
      taskCount: 4,
      introTitle: 'Identificar Letra Incorrecta - Nivel 1',
      introDetail:
          'Vas a ver palabras. Una letra en cada palabra está equivocada. '
          'Debes encontrar y tocar la letra que no pertenece a esa palabra.',
      introVoice:
          'Vas a ver palabras. Una letra en cada palabra está equivocada. '
          'Debes encontrar y tocar la letra que no pertenece a esa palabra.',
    ),
    ScreeningPhaseConfig(
      phase: ScreeningPhase.completeWord,
      activityType: 'complete_word',
      taskType: 'complete_word',
      label: 'Completar palabra',
      hudLabel: 'COMPLETAR',
      helpText: 'Completar palabra con letra faltante',
      icon: Icons.auto_fix_high_rounded,
      accent: AppColors.secondary,
      firstTask: 28,
      taskCount: 4,
      introTitle: 'Completar Palabra - Nivel 1',
      introDetail:
          'Vas a ver palabras incompletas. Falta una o más letras. '
          'Tú debes escribir la palabra completa en el teclado.',
      introVoice:
          'Vas a ver palabras incompletas. Falta una o más letras. '
          'Tú debes escribir la palabra completa en el teclado.',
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
