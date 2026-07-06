import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';

/// Estado de conexión al backend como [StatusBanner] animado.
///
/// Muestra: comprobando (info + spinner), conectado (success) o
/// sin conexión (error + botón de reintento).
class ConnectionBanner extends StatelessWidget {
  final bool isChecking;
  final bool isConnected;
  final VoidCallback onRetry;

  const ConnectionBanner({
    super.key,
    required this.isChecking,
    required this.isConnected,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final (type, message, accent) = isChecking
        ? (
            StatusBannerType.info,
            'Conectando con el servidor...',
            AppColors.info,
          )
        : isConnected
            ? (
                StatusBannerType.success,
                'Servidor conectado: todo listo para jugar',
                AppColors.success,
              )
            : (
                StatusBannerType.error,
                'Servidor no disponible: el test de cribado necesita conexión',
                AppColors.error,
              );

    return StatusBanner(
      type: type,
      message: message,
      trailing: isChecking
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                valueColor: AlwaysStoppedAnimation(AppColors.info),
              ),
            )
          : TapScale(
              onTap: onRetry,
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.refresh_rounded, color: accent, size: 20),
              ),
            ),
    );
  }
}
