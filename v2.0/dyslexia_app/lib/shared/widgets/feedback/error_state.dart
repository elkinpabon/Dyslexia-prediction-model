import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import 'empty_state.dart';

/// Estado de error con botón de reintento.
class ErrorState extends StatelessWidget {
  final String title;
  final String? message;
  final VoidCallback? onRetry;

  const ErrorState({
    super.key,
    this.title = 'Algo salió mal',
    this.message,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: Icons.cloud_off_rounded,
      color: AppColors.error,
      title: title,
      message: message ?? 'Revisa tu conexión e inténtalo otra vez.',
      actionLabel: onRetry != null ? 'Reintentar' : null,
      onAction: onRetry,
    );
  }
}
