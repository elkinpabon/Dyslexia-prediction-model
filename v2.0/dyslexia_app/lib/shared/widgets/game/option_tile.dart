import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../animations/tap_scale.dart';

enum OptionTileState { idle, selected, correct, incorrect, disabled }

/// Opción grande y tocable para juegos (letra, palabra o texto).
///
/// Estados visuales animados con AnimatedContainer: reposo, seleccionada,
/// correcta (verde + pop), incorrecta (rojo). Táctil y legible para niños.
class OptionTile extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;
  final OptionTileState state;
  final Color accent;
  final double fontSize;
  final double? width;
  final double? height;

  /// Margen interior. En casillas pequeñas conviene quitarlo para que la
  /// letra no quede recortada.
  final EdgeInsetsGeometry padding;

  const OptionTile({
    super.key,
    required this.text,
    this.onTap,
    this.state = OptionTileState.idle,
    this.accent = AppColors.primary,
    this.fontSize = 32,
    this.width,
    this.height,
    this.padding = const EdgeInsets.symmetric(
      horizontal: AppSpacing.xl,
      vertical: AppSpacing.lg,
    ),
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    final (bg, border, fg) = switch (state) {
      OptionTileState.idle => (
        colors.surface,
        colors.border,
        colors.textPrimary,
      ),
      OptionTileState.selected => (
        accent.withValues(alpha: 0.12),
        accent,
        accent,
      ),
      OptionTileState.correct => (
        AppColors.success.withValues(alpha: 0.15),
        AppColors.success,
        AppColors.success,
      ),
      OptionTileState.incorrect => (
        AppColors.error.withValues(alpha: 0.12),
        AppColors.error,
        AppColors.error,
      ),
      OptionTileState.disabled => (
        colors.surfaceAlt,
        colors.border,
        colors.textSecondary.withValues(alpha: 0.5),
      ),
    };

    final highlighted =
        state == OptionTileState.correct || state == OptionTileState.selected;

    return TapScale(
      onTap: state == OptionTileState.disabled ? null : onTap,
      child: AnimatedScale(
        // Pequeño "pop" al acertar: alegre pero barato.
        scale: state == OptionTileState.correct ? 1.06 : 1.0,
        duration: AppMotion.base,
        curve: AppMotion.playful,
        child: AnimatedContainer(
          duration: AppMotion.base,
          curve: AppMotion.standard,
          width: width,
          height: height,
          padding: padding,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: AppRadius.lgAll,
            border: Border.all(
              color: border,
              width: state == OptionTileState.idle ? 1 : 2.4,
            ),
            boxShadow: highlighted
                ? AppShadows.medium(border)
                : AppShadows.low(Colors.black),
          ),
          alignment: Alignment.center,
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              color: fg,
              letterSpacing: 1.2,
            ),
          ),
        ),
      ),
    );
  }
}
