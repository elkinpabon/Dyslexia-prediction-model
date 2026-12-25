import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/widgets.dart';

/// Mosaico de letras para escribir la palabra dictada tocando cada letra.
///
/// Sustituye al teclado del sistema: las teclas son grandes, solo hay las
/// letras que hacen falta para la palabra y las que se confunden con ellas,
/// y nada sugiere ni corrige lo que escribe el niño.
class DictationLetterKeyboard extends StatelessWidget {
  final List<String> letters;
  final bool enabled;
  final ValueChanged<String> onLetter;

  const DictationLetterKeyboard({
    super.key,
    required this.letters,
    required this.enabled,
    required this.onLetter,
  });

  /// Lado máximo de una tecla (tablets).
  static const double _maxTile = 88;

  /// Lado de una tecla cuando el alto no está acotado.
  static const double _looseTile = 72;

  /// Proporción de la letra respecto al lado de la tecla.
  static const double _fontRatio = 0.5;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (!constraints.hasBoundedHeight) {
          return _keys(_looseTile, AppSpacing.md);
        }
        // Las teclas se reparten en el espacio libre: en un celular quedan
        // en dos filas, todas a la vista y sin deslizar.
        final fit = GridFit.best(
          count: letters.length,
          space: constraints.biggest,
          spacing: AppSpacing.sm,
          maxCell: _maxTile,
        );
        return Center(
          child: SizedBox(
            width: fit.width,
            child: _keys(fit.cell, fit.spacing),
          ),
        );
      },
    );
  }

  Widget _keys(double size, double spacing) {
    return Wrap(
      spacing: spacing,
      runSpacing: spacing,
      alignment: WrapAlignment.center,
      children: [
        for (final letter in letters)
          OptionTile(
            key: ValueKey('letra-$letter'),
            text: letter,
            width: size,
            height: size,
            padding: EdgeInsets.zero,
            fontSize: size * _fontRatio,
            accent: AppColors.activityDictation,
            state: enabled ? OptionTileState.idle : OptionTileState.disabled,
            onTap: enabled ? () => onLetter(letter) : null,
          ),
      ],
    );
  }
}

/// Tecla para borrar la última letra escrita.
class DictationDeleteKey extends StatelessWidget {
  final VoidCallback? onTap;
  final double size;

  const DictationDeleteKey({
    super.key,
    required this.onTap,
    required this.size,
  });

  static const double _iconRatio = 0.45;
  static const double _fillAlpha = 0.12;
  static const double _disabledAlpha = 0.35;

  @override
  Widget build(BuildContext context) {
    const accent = AppColors.activityDictation;
    final active = onTap != null;
    return Semantics(
      button: true,
      enabled: active,
      label: 'Borrar letra',
      child: TapScale(
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: _fillAlpha),
            borderRadius: AppRadius.lgAll,
          ),
          child: Icon(
            Icons.backspace_rounded,
            size: size * _iconRatio,
            color: accent.withValues(alpha: active ? 1 : _disabledAlpha),
          ),
        ),
      ),
    );
  }
}
