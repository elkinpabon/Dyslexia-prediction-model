import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../animations/tap_scale.dart';

enum AppButtonVariant { primary, secondary, outline, ghost, danger }

enum AppButtonSize { medium, large }

/// Botón único del design system.
///
/// Cubre todos los estados: normal, presionado (escala), loading, disabled.
/// Variantes:
/// - [AppButtonVariant.primary]   CTA principal (relleno primario + sombra)
/// - [AppButtonVariant.secondary] acción alterna (relleno secundario)
/// - [AppButtonVariant.outline]   acción de menor peso
/// - [AppButtonVariant.ghost]     acción terciaria sin borde
/// - [AppButtonVariant.danger]    acciones destructivas
class AppButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final AppButtonSize size;
  final IconData? icon;
  final bool isLoading;
  final bool expanded;

  /// Color de énfasis opcional (p. ej. el color de una actividad).
  final Color? color;

  const AppButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.medium,
    this.icon,
    this.isLoading = false,
    this.expanded = false,
    this.color,
  });

  const AppButton.primary({
    super.key,
    required this.label,
    this.onPressed,
    this.size = AppButtonSize.medium,
    this.icon,
    this.isLoading = false,
    this.expanded = false,
    this.color,
  }) : variant = AppButtonVariant.primary;

  const AppButton.outline({
    super.key,
    required this.label,
    this.onPressed,
    this.size = AppButtonSize.medium,
    this.icon,
    this.isLoading = false,
    this.expanded = false,
    this.color,
  }) : variant = AppButtonVariant.outline;

  const AppButton.ghost({
    super.key,
    required this.label,
    this.onPressed,
    this.size = AppButtonSize.medium,
    this.icon,
    this.isLoading = false,
    this.expanded = false,
    this.color,
  }) : variant = AppButtonVariant.ghost;

  bool get _enabled => onPressed != null && !isLoading;

  Color _fillColor() {
    switch (variant) {
      case AppButtonVariant.primary:
        return color ?? AppColors.primary;
      case AppButtonVariant.secondary:
        return color ?? AppColors.secondary;
      case AppButtonVariant.danger:
        return AppColors.error;
      case AppButtonVariant.outline:
      case AppButtonVariant.ghost:
        return Colors.transparent;
    }
  }

  @override
  Widget build(BuildContext context) {
    final filled = variant == AppButtonVariant.primary ||
        variant == AppButtonVariant.secondary ||
        variant == AppButtonVariant.danger;
    final fill = _fillColor();
    final accent = color ??
        (variant == AppButtonVariant.danger
            ? AppColors.error
            : AppColors.primary);
    final foreground = filled ? Colors.white : accent;
    final height = size == AppButtonSize.large ? 60.0 : 52.0;
    final fontSize = size == AppButtonSize.large ? 18.0 : 16.0;

    final child = AnimatedOpacity(
      duration: AppMotion.fast,
      opacity: _enabled ? 1 : 0.55,
      child: Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxl),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: AppRadius.mdAll,
          border: variant == AppButtonVariant.outline
              ? Border.all(color: accent, width: 1.6)
              : null,
          boxShadow:
              filled && _enabled ? AppShadows.medium(fill) : null,
        ),
        child: Row(
          mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // AnimatedSwitcher para transicionar entre loading y contenido.
            AnimatedSwitcher(
              duration: AppMotion.base,
              switchInCurve: AppMotion.standard,
              switchOutCurve: AppMotion.standard,
              child: isLoading
                  ? SizedBox(
                      key: const ValueKey('loading'),
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        valueColor: AlwaysStoppedAnimation(foreground),
                      ),
                    )
                  : Row(
                      key: const ValueKey('content'),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (icon != null) ...[
                          Icon(icon, color: foreground, size: fontSize + 4),
                          const SizedBox(width: AppSpacing.sm),
                        ],
                        Text(
                          label,
                          style: TextStyle(
                            color: foreground,
                            fontSize: fontSize,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );

    return TapScale(
      onTap: _enabled ? onPressed : null,
      child: expanded ? SizedBox(width: double.infinity, child: child) : child,
    );
  }
}
