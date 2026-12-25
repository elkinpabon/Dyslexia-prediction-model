import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

class ConnectionStatusButton extends StatelessWidget {
  final bool isChecking;
  final bool isConnected;
  final VoidCallback onRetry;
  final bool showLabel;

  const ConnectionStatusButton({
    super.key,
    required this.isChecking,
    required this.isConnected,
    required this.onRetry,
    this.showLabel = false,
  });

  @override
  Widget build(BuildContext context) {
    final (icon, color, status) = isChecking
        ? (Icons.sync_rounded, AppColors.info, 'Comprobando la conexión…')
        : isConnected
        ? (
            Icons.check_circle_outline_rounded,
            AppColors.success,
            'Servicio disponible',
          )
        : (
            Icons.cloud_off_rounded,
            AppColors.warning,
            'Servicio no disponible',
          );

    final tooltip = 'Estado de conexión: $status';
    Future<void> openStatus() async {
      final retry = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          scrollable: true,
          title: const Text('Estado de conexión'),
          content: Text(
            !isChecking && !isConnected
                ? '$status. Comprueba tu conexión a internet y vuelve a intentarlo. '
                      'El servicio puede tardar unos segundos en estar disponible.'
                : isChecking
                ? '$status Si el servicio estaba en reposo, puede tardar '
                      'hasta un minuto en responder.'
                : status,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cerrar'),
            ),
            if (!isChecking)
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Comprobar de nuevo'),
              ),
          ],
        ),
      );
      if (retry == true && context.mounted) onRetry();
    }

    final statusIcon = Icon(icon, color: color);
    if (!showLabel) {
      return IconButton(
        tooltip: tooltip,
        icon: statusIcon,
        onPressed: openStatus,
      );
    }

    return Tooltip(
      message: tooltip,
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, AppSpacing.huge),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          foregroundColor: context.colors.textPrimary,
          backgroundColor: context.colors.surface,
        ),
        onPressed: openStatus,
        icon: statusIcon,
        label: Text(
          isChecking
              ? 'Comprobando…'
              : isConnected
              ? 'Disponible'
              : 'Sin servicio',
        ),
      ),
    );
  }
}
