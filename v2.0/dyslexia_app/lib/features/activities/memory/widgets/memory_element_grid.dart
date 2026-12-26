import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/widgets.dart';

/// Teclado de letras y números. Las teclas se reparten en el espacio libre:
/// todas caben a la vez, tan grandes como se pueda, sin deslizar.
class MemoryElementGrid extends StatelessWidget {
  final List<String> elements;
  final bool enabled;
  final ValueChanged<String> onElementTap;

  const MemoryElementGrid({
    super.key,
    required this.elements,
    required this.enabled,
    required this.onElementTap,
  });

  static const double _maxTile = 124;
  static const double _fontRatio = 0.4;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final fit = GridFit.best(
          count: elements.length,
          space: constraints.biggest,
          spacing: context.isCompactLandscape ? AppSpacing.sm : AppSpacing.lg,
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
        for (final element in elements)
          OptionTile(
            text: element,
            width: size,
            height: size,
            padding: EdgeInsets.zero,
            fontSize: size * _fontRatio,
            accent: AppColors.activityMemory,
            state: enabled ? OptionTileState.idle : OptionTileState.disabled,
            onTap: enabled ? () => onElementTap(element) : null,
          ),
      ],
    );
  }
}
