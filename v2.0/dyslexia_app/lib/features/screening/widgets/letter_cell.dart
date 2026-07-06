import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';

/// Celda compacta de letra para cuadrículas densas (búsqueda visual,
/// teclado de memoria, letras de una palabra).
///
/// Es la versión "mini" de OptionTile: mismo lenguaje visual del design
/// system pero sin padding interno fijo, para que quepa en grillas 6x6.
class LetterCell extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;
  final Color accent;
  final double fontSize;
  final double? width;
  final double? height;

  const LetterCell({
    super.key,
    required this.text,
    required this.accent,
    this.onTap,
    this.fontSize = 28,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return TapScale(
      onTap: onTap,
      child: Container(
        width: width,
        height: height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: AppRadius.smAll,
          border: Border.all(
            color: accent.withValues(alpha: 0.4),
            width: 1.6,
          ),
          boxShadow: AppShadows.low(Colors.black),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
            color: colors.textPrimary,
          ),
        ),
      ),
    );
  }
}
