import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

enum AppSnackbarType { success, error, warning, info }

/// Snackbars consistentes con icono y color semántico.
abstract final class AppSnackbar {
  static void show(
    BuildContext context,
    String message, {
    AppSnackbarType type = AppSnackbarType.info,
  }) {
    final (color, icon) = switch (type) {
      AppSnackbarType.success => (AppColors.success, Icons.check_circle_rounded),
      AppSnackbarType.error => (AppColors.error, Icons.error_rounded),
      AppSnackbarType.warning => (AppColors.warning, Icons.warning_rounded),
      AppSnackbarType.info => (AppColors.info, Icons.info_rounded),
    };

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: color,
          content: Row(
            children: [
              Icon(icon, color: Colors.white, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  message,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      );
  }

  static void success(BuildContext context, String message) =>
      show(context, message, type: AppSnackbarType.success);
  static void error(BuildContext context, String message) =>
      show(context, message, type: AppSnackbarType.error);
  static void warning(BuildContext context, String message) =>
      show(context, message, type: AppSnackbarType.warning);
  static void info(BuildContext context, String message) =>
      show(context, message, type: AppSnackbarType.info);
}
