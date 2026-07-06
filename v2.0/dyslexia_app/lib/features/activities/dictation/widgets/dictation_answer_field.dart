import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

/// Campo de respuesta grande, centrado y amigable para que el niño
/// escriba la palabra dictada.
class DictationAnswerField extends StatelessWidget {
  final TextEditingController controller;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onSubmitted;

  const DictationAnswerField({
    super.key,
    required this.controller,
    required this.enabled,
    this.onChanged,
    this.onSubmitted,
  });

  static const double _fontSize = 36;
  static const double _hintFontSize = 24;
  static const double _letterSpacing = 4;
  static const double _borderWidth = 2.4;
  static const double _enabledBorderAlpha = 0.6;
  static const double _disabledBorderAlpha = 0.25;
  static const double _hintAlpha = 0.6;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    const accent = AppColors.activityDictation;

    return AnimatedContainer(
      duration: AppMotion.base,
      curve: AppMotion.standard,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xl,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.lgAll,
        border: Border.all(
          color: accent.withValues(
            alpha: enabled ? _enabledBorderAlpha : _disabledBorderAlpha,
          ),
          width: _borderWidth,
        ),
        boxShadow: AppShadows.low(accent),
      ),
      child: TextField(
        controller: controller,
        enabled: enabled,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: _fontSize,
          fontWeight: FontWeight.w800,
          letterSpacing: _letterSpacing,
          color: colors.textPrimary,
        ),
        decoration: InputDecoration(
          hintText: 'Escribe aquí...',
          hintStyle: TextStyle(
            color: colors.textSecondary.withValues(alpha: _hintAlpha),
            fontSize: _hintFontSize,
          ),
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
        ),
        onChanged: onChanged,
        onSubmitted: (_) => onSubmitted?.call(),
      ),
    );
  }
}
