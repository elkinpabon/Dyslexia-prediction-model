import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Identidad visual (nombre, color e icono) de cada actividad dentro de la
/// feature de estadísticas. Centraliza el mapeo `activityId -> estilo` que
/// antes vivía duplicado en las pantallas.
class ActivityStyle {
  final String label;
  final Color color;
  final IconData icon;

  const ActivityStyle({
    required this.label,
    required this.color,
    required this.icon,
  });

  static const Map<String, ActivityStyle> _byId = {
    // Sin esta entrada el historial mostraba el identificador interno.
    'screening_test': ActivityStyle(
      label: 'Prueba de cribado',
      color: AppColors.screening,
      icon: Icons.fact_check_rounded,
    ),
    'sequence': ActivityStyle(
      label: 'Secuencias',
      color: AppColors.activityVisual,
      icon: Icons.timeline_rounded,
    ),
    'mirror': ActivityStyle(
      label: 'Simetría',
      color: AppColors.activitySoundLetter,
      icon: Icons.flip_rounded,
    ),
    'rhythm': ActivityStyle(
      label: 'Ritmo',
      color: AppColors.activityDictation,
      icon: Icons.music_note_rounded,
    ),
    'speed': ActivityStyle(
      label: 'Velocidad',
      color: AppColors.activitySpelling,
      icon: Icons.speed_rounded,
    ),
    'memory': ActivityStyle(
      label: 'Memoria',
      color: AppColors.activityMemory,
      icon: Icons.psychology_rounded,
    ),
    'text': ActivityStyle(
      label: 'Lenguaje',
      color: AppColors.screening,
      icon: Icons.menu_book_rounded,
    ),
  };

  /// Estilo para un `activityId`; si no se reconoce, usa la marca primaria.
  static ActivityStyle of(String activityId) =>
      _byId[activityId] ??
      ActivityStyle(
        label: activityId,
        color: AppColors.primary,
        icon: Icons.assessment_rounded,
      );

  /// Paleta cíclica para series de gráficas (pie, barras, etc.).
  static const List<Color> chartPalette = [
    AppColors.activityVisual,
    AppColors.activitySoundLetter,
    AppColors.activityMemory,
    AppColors.activityDictation,
    AppColors.activitySpelling,
    AppColors.accent,
    AppColors.info,
  ];

  /// Color semántico según nivel de acierto (umbrales heredados de la
  /// versión anterior de la pantalla).
  static Color accuracyColor(double accuracy) {
    if (accuracy >= 0.8) return AppColors.success;
    if (accuracy >= 0.6) return AppColors.warning;
    return AppColors.error;
  }
}
