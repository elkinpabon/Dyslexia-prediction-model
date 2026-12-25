import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import 'app_dialog.dart';

enum TeacherHelp { menu, screening, practice }

class TeacherHelpButton extends StatelessWidget {
  final TeacherHelp topic;
  final bool showLabel;

  /// Color del botón cuando va sobre un fondo de color.
  final Color? color;

  const TeacherHelpButton({
    super.key,
    required this.topic,
    this.showLabel = false,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final (title, sections) = switch (topic) {
      TeacherHelp.menu => (
        'Guía para docentes',
        [
          (
            '1. Abre Perfiles',
            'Crea o elige el perfil del niño. Confirma que tienes autorización antes de registrar sus datos.',
          ),
          (
            '2. Elige una actividad',
            'Usa la prueba de cribado para obtener una orientación inicial, o los juegos para practicar.',
          ),
          (
            '3. Consulta el historial',
            'Entra en Perfiles y toca Ver resultados.',
          ),
        ],
      ),
      TeacherHelp.screening => (
        '¿Qué es la prueba de cribado?',
        [
          (
            'Qué incluye',
            'Es una prueba breve de 32 tareas de letras, sonidos, memoria y palabras.',
          ),
          (
            'Antes de empezar',
            'Reserva unos 15 minutos, busca un lugar tranquilo y comprueba el audio. Aclara las instrucciones sin sugerir respuestas.',
          ),
          (
            'Cómo interpretar el resultado',
            'Ayuda a identificar señales que conviene revisar con un profesional. No confirma ni descarta la dislexia.',
          ),
        ],
      ),
      TeacherHelp.practice => (
        '¿Para qué sirven los juegos?',
        [
          (
            'Qué puedes practicar',
            'Son cinco juegos independientes: distinguir letras, unir sonidos con letras, recordar secuencias, escribir al dictado y encontrar errores ortográficos.',
          ),
          (
            'Juega a tu ritmo',
            'Puedes repetirlos. No generan un resultado de cribado. Las actividades de audio pueden necesitar internet.',
          ),
        ],
      ),
    };
    void openHelp() => showAppDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        constraints: const BoxConstraints(maxWidth: 560),
        insetPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        scrollable: true,
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.md,
          children: [
            for (final (heading, details) in sections)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.xs,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      heading,
                      style: Theme.of(dialogContext).textTheme.titleSmall,
                    ),
                  ),
                  Text(details),
                ],
              ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );

    const icon = Icon(Icons.info_outline_rounded);
    if (showLabel) {
      return Tooltip(
        message: title,
        child: TextButton.icon(
          style: TextButton.styleFrom(
            foregroundColor: color,
            minimumSize: const Size(0, AppSpacing.huge),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          ),
          onPressed: openHelp,
          icon: icon,
          label: const Text('Más información'),
        ),
      );
    }
    return IconButton(
      tooltip: title,
      icon: icon,
      color: color,
      onPressed: openHelp,
    );
  }
}
