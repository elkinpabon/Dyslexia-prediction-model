import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

enum StatusBannerType { success, error, warning, info }

/// Banner de estado inline (p. ej. conexión al servidor, avisos).
/// Anima el cambio de tipo con AnimatedContainer/AnimatedSwitcher.
class StatusBanner extends StatelessWidget {
  final StatusBannerType type;
  final String message;
  final Widget? trailing;

  const StatusBanner({
    super.key,
    required this.type,
    required this.message,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final (color, icon) = switch (type) {
      StatusBannerType.success => (AppColors.success, Icons.check_circle_rounded),
      StatusBannerType.error => (AppColors.error, Icons.error_rounded),
      StatusBannerType.warning => (AppColors.warning, Icons.warning_rounded),
      StatusBannerType.info => (AppColors.info, Icons.info_rounded),
    };

    return AnimatedContainer(
      duration: AppMotion.base,
      curve: AppMotion.standard,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          AnimatedSwitcher(
            duration: AppMotion.base,
            child: Icon(icon, key: ValueKey(type), color: color, size: 22),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}
