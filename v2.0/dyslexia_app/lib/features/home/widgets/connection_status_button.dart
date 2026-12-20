import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

class ConnectionStatusButton extends StatelessWidget {
  final bool isChecking;
  final bool isConnected;
  final VoidCallback onRetry;

  const ConnectionStatusButton({
    super.key,
    required this.isChecking,
    required this.isConnected,
    required this.onRetry,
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

    return IconButton(
      tooltip: 'Estado de conexión: $status',
      icon: Icon(icon, color: color),
      onPressed: () async {
        final retry = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            scrollable: true,
            title: const Text('Estado de conexión'),
            content: Text(
              !isChecking && !isConnected
                  ? '$status. Comprueba tu conexión a internet y vuelve a intentarlo. '
                        'El servicio puede tardar unos segundos en estar disponible.'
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
      },
    );
  }
}
