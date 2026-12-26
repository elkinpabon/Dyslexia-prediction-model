import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';

/// Ficha de juguete con una letra o una palabra: la pieza que se toca en
/// todas las tareas del cribado.
///
/// Todas las fichas de una tarea son idénticas salvo por su texto: ni el
/// color ni la forma dan pistas. Sin [onTap] se ve apagada.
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

  /// Canto inferior que le da volumen.
  static const double _edge = 5;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return TapScale(
      onTap: onTap,
      pressedScale: 0.92,
      child: AnimatedOpacity(
        duration: AppMotion.base,
        opacity: onTap == null ? 0.5 : 1,
        child: Container(
          width: width,
          height: height,
          padding: const EdgeInsets.only(bottom: _edge),
          decoration: BoxDecoration(
            color: Color.lerp(accent, Colors.black, 0.12),
            borderRadius: AppRadius.lgAll,
          ),
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: AppRadius.lgAll,
              border: Border.all(color: accent, width: 2.4),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                text,
                style: TextStyle(
                  fontSize: fontSize,
                  height: 1.15,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                  letterSpacing: 1,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
