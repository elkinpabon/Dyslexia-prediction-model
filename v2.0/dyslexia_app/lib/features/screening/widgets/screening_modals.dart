import 'package:flutter/material.dart';

import '../../../shared/widgets/widgets.dart';

/// Diálogos del cribado dirigidos a la persona adulta que acompaña.
abstract final class ScreeningModals {
  /// Confirmación al intentar salir del test (el progreso se conserva).
  static Future<bool> confirmExit(BuildContext context) {
    return showAppConfirmDialog(
      context,
      title: '¿Quieres salir?',
      message:
          'Si sales ahora, la prueba se pausará. Podrás continuar '
          'desde «Pruebas sin terminar» durante las próximas 24 horas.',
      confirmLabel: 'Salir',
      cancelLabel: 'Cancelar',
      icon: Icons.logout_rounded,
      destructive: true,
    );
  }

  /// Ofrece continuar un test interrumpido (o empezar de nuevo).
  static Future<bool?> confirmResume(
    BuildContext context, {
    required int completedTasks,
    required int totalTasks,
  }) {
    return showAppDialog<bool>(
      context: context,
      builder: (dialogContext) => AppDialog(
        title: 'Prueba sin terminar',
        message: '$completedTasks de $totalTasks tareas completadas.',
        icon: Icons.restore_rounded,
        actions: [
          AppButton.outline(
            label: 'Empezar de nuevo',
            onPressed: () => Navigator.pop(dialogContext, false),
          ),
          AppButton(
            label: 'Continuar',
            onPressed: () => Navigator.pop(dialogContext, true),
          ),
        ],
      ),
    );
  }
}
