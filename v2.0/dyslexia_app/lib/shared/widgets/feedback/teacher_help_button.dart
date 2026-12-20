import 'package:flutter/material.dart';

enum TeacherHelp { menu, screening, practice }

class TeacherHelpButton extends StatelessWidget {
  final TeacherHelp topic;
  final Color? color;

  const TeacherHelpButton({super.key, required this.topic, this.color});

  static const _screening =
      'Es una prueba breve de 32 tareas de letras, sonidos, memoria y '
      'palabras. Ayuda a identificar señales que conviene revisar con un '
      'profesional. El resultado no confirma ni descarta la dislexia.\n\n'
      'Reserva unos 15 minutos, elige un lugar tranquilo y comprueba el audio. '
      'Acompaña al niño y aclara las instrucciones sin sugerir respuestas.';

  static const _practice =
      'Son cinco juegos independientes: distinguir letras, unir sonidos con '
      'letras, recordar secuencias, escribir al dictado y encontrar errores '
      'ortográficos. Puedes repetirlos a tu ritmo. No generan una alerta de '
      'dislexia. Las actividades de audio pueden necesitar internet.';

  @override
  Widget build(BuildContext context) {
    final (title, message) = switch (topic) {
      TeacherHelp.menu => (
        'Guía para docentes',
        '1. Abre Perfiles y crea o elige el perfil del niño. Confirma que '
            'tienes autorización antes de registrar sus datos.\n\n'
            '2. Elige Prueba de cribado si quieres obtener una orientación '
            'inicial, o Juegos de práctica para ejercitar habilidades sin '
            'generar un resultado de cribado.\n\n'
            '3. Para consultar el historial, entra en Perfiles y toca Ver resultados.',
      ),
      TeacherHelp.screening => ('¿Qué es la prueba de cribado?', _screening),
      TeacherHelp.practice => ('¿Para qué sirven los juegos?', _practice),
    };
    return IconButton(
      color: color,
      tooltip: title,
      icon: const Icon(Icons.info_outline_rounded),
      onPressed: () => showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          scrollable: true,
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Entendido'),
            ),
          ],
        ),
      ),
    );
  }
}
