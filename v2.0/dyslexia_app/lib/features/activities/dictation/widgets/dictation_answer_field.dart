import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

/// Casilla grande donde aparece lo que el niño va escribiendo con el
/// mosaico de letras. No es un campo de texto: no abre el teclado del
/// sistema.
class DictationAnswerField extends StatelessWidget {
  /// Letras escritas hasta ahora.
  final String text;
  final bool enabled;

  /// Versión baja para celulares en horizontal.
  final bool compact;

  const DictationAnswerField({
    super.key,
    required this.text,
    required this.enabled,
    this.compact = false,
  });

  /// Texto de la casilla mientras está vacía.
  static const String hint = 'Toca las letras';

  static const double height = 88;
  static const double compactHeight = 56;
  static const double _fontSize = 36;
  static const double _compactFontSize = 30;
  static const double _hintFontSize = 24;
  static const double _compactHintFontSize = 20;
  static const double _letterSpacing = 4;
  static const double _borderWidth = 2.4;
  static const double _enabledBorderAlpha = 0.6;
  static const double _disabledBorderAlpha = 0.25;
  static const double _hintAlpha = 0.6;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    const accent = AppColors.activityDictation;
    final empty = text.isEmpty;

    return AnimatedContainer(
      duration: AppMotion.base,
      curve: AppMotion.standard,
      height: compact ? compactHeight : height,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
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
      // Una palabra larga se encoge antes que salirse de la casilla.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          empty ? hint : text,
          maxLines: 1,
          style: empty
              ? TextStyle(
                  color: colors.textSecondary.withValues(alpha: _hintAlpha),
                  fontSize: compact ? _compactHintFontSize : _hintFontSize,
                )
              : TextStyle(
                  fontSize: compact ? _compactFontSize : _fontSize,
                  fontWeight: FontWeight.w800,
                  letterSpacing: _letterSpacing,
                  color: colors.textPrimary,
                ),
        ),
      ),
    );
  }
}
