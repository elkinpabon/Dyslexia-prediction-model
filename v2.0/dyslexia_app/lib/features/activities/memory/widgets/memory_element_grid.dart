import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/widgets.dart';

/// Teclado de elementos (letras y números) con OptionTile grandes y tocables.
class MemoryElementGrid extends StatelessWidget {
  final List<String> elements;
  final bool enabled;
  final ValueChanged<String> onElementTap;

  /// Reparte las teclas en el espacio disponible en lugar de usar un tamaño
  /// fijo: en celular todas caben a la vez sin deslizar.
  final bool fill;

  const MemoryElementGrid({
    super.key,
    required this.elements,
    required this.enabled,
    required this.onElementTap,
    this.fill = false,
  });

  static const double _tileSize = 84;
  static const double _tileFontSize = 32;

  @override
  Widget build(BuildContext context) {
    if (!fill) return _keys(_tileSize, AppSpacing.md);
    return LayoutBuilder(
      builder: (context, constraints) {
        final fit = GridFit.best(
          count: elements.length,
          space: constraints.biggest,
          spacing: AppSpacing.sm,
          maxCell: _tileSize,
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
        for (final element in elements)
          OptionTile(
            text: element,
            width: size,
            height: size,
            padding: EdgeInsets.zero,
            fontSize: _tileFontSize * size / _tileSize,
            accent: AppColors.activityMemory,
            state: enabled ? OptionTileState.idle : OptionTileState.disabled,
            onTap: enabled ? () => onElementTap(element) : null,
          ),
      ],
    );
  }
}
