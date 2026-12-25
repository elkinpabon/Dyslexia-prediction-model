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
      hudLabel: 'VISUAL',
      helpText:
          'Busca la letra que se indica y tócala. Fíjate bien: hay letras muy parecidas.',
      icon: Icons.remove_red_eye_rounded,
      accent: AppColors.activityVisual,
      firstTask: 0,
      taskCount: 5,
      introTitle: 'Discriminación Visual',
      introDetail:
          'Vas a ver varias letras muy parecidas. Arriba dice cuál debes buscar. '
          'Encuéntrala y tócala. No hay límite de tiempo, así que observa con cuidado.',
      introVoice:
          'Vas a ver varias letras muy parecidas. Arriba dice cuál debes buscar. '
          'Encuéntrala y tócala. No hay límite de tiempo, así que observa con cuidado.',
    ),
    ScreeningPhaseConfig(
      phase: ScreeningPhase.auditory,
      activityType: 'auditory',
      taskType: 'auditory',
      label: 'Sonidos y letras',
      hudLabel: 'AUDITIVO',
      helpText:
          'Toca el botón para escuchar el sonido y luego toca la letra que suena así.',
      icon: Icons.hearing_rounded,
      accent: AppColors.activitySoundLetter,
      firstTask: 5,
      taskCount: 5,
      introTitle: 'Sonidos y Letras',
      introDetail:
          'Toca el botón para escuchar un sonido. Después verás cuatro letras. '
          'Toca la letra que corresponde a ese sonido. Puedes escucharlo otra vez si lo necesitas.',
      introVoice:
          'Toca el botón para escuchar un sonido. Después verás cuatro letras. '
          'Toca la letra que corresponde a ese sonido. Puedes escucharlo otra vez si lo necesitas.',
    ),
    ScreeningPhaseConfig(
      phase: ScreeningPhase.memory,
      activityType: 'memory_sequential',
      taskType: 'memory',
      label: 'Memoria secuencial',
      hudLabel: 'MEMORIA',
      helpText: 'Toca las letras en el mismo orden en que aparecieron.',
      icon: Icons.psychology_rounded,
      accent: AppColors.activityMemory,
      firstTask: 10,
      taskCount: 5,
      introTitle: 'Memoria Secuencial',
      introDetail:
          'Vas a ver unas letras, una por una. Recuerda el orden en que aparecen. '
          'Después, toca las letras en ese mismo orden.',
      introVoice:
          'Vas a ver unas letras, una por una. Recuerda el orden en que aparecen. '
          'Después, toca las letras en ese mismo orden.',
    ),
    ScreeningPhaseConfig(
      phase: ScreeningPhase.dictation,
      activityType: 'dictation',
      taskType: 'dictation',
      label: 'Dictado',
      hudLabel: 'DICTADO',
      helpText:
          'Toca el botón para escuchar la palabra y luego toca la que está bien escrita.',
      icon: Icons.edit_note_rounded,
      accent: AppColors.activityDictation,
      firstTask: 15,
      taskCount: 5,
      introTitle: 'Dictado',
      introDetail:
          'Toca el botón para escuchar una palabra. Después verás cuatro formas de escribirla. '
          'Toca la que está bien escrita. Puedes escucharla otra vez si lo necesitas.',
      introVoice:
          'Toca el botón para escuchar una palabra. Después verás cuatro formas de escribirla. '
          'Toca la que está bien escrita. Puedes escucharla otra vez si lo necesitas.',
    ),
    ScreeningPhaseConfig(
      phase: ScreeningPhase.speed,
      activityType: 'speed_grammar',
      taskType: 'speed',
      label: 'Velocidad y gramática',
      hudLabel: 'VELOCIDAD',
      helpText:
          'Lee la oración. Toca SIN ERROR si está bien escrita o CON ERROR si tiene un error.',
      icon: Icons.speed_rounded,
      accent: AppColors.accent,
      firstTask: 20,
      taskCount: 4,
      introTitle: 'Velocidad y Gramática',
      introDetail:
          'Vas a leer una oración. Fíjate si está bien escrita. '
          'Toca SIN ERROR si está bien, o CON ERROR si encuentras algún error.',
      introVoice:
          'Vas a leer una oración. Fíjate si está bien escrita. '
          'Toca SIN ERROR si está bien, o CON ERROR si encuentras algún error.',
    ),
    ScreeningPhaseConfig(
      phase: ScreeningPhase.wrongLetter,
      activityType: 'identify_wrong_letter',
      taskType: 'identify_wrong_letter',
      label: 'Letra intrusa',
      hudLabel: 'IDENTIFICAR',
      helpText:
          'Una letra de la palabra está equivocada. Encuéntrala y tócala.',
      icon: Icons.search_rounded,
      accent: AppColors.activitySpelling,
      firstTask: 24,
      taskCount: 4,
      introTitle: 'Letra Intrusa',
      introDetail:
          'Vas a ver una palabra con una letra equivocada. '
          'Encuentra la letra que no pertenece a esa palabra y tócala.',
      introVoice:
          'Vas a ver una palabra con una letra equivocada. '
          'Encuentra la letra que no pertenece a esa palabra y tócala.',
    ),
    ScreeningPhaseConfig(
      phase: ScreeningPhase.completeWord,
      activityType: 'complete_word',
      taskType: 'complete_word',
      label: 'Completar palabra',
      hudLabel: 'COMPLETAR',
      helpText: 'Toca la letra que falta para completar la palabra.',
      icon: Icons.auto_fix_high_rounded,
      accent: AppColors.secondary,
      firstTask: 28,
      taskCount: 4,
      introTitle: 'Completar Palabra',
      introDetail:
          'Vas a ver una palabra a la que le falta una letra. '
          'Toca la letra que completa la palabra.',
      introVoice:
          'Vas a ver una palabra a la que le falta una letra. '
          'Toca la letra que completa la palabra.',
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
