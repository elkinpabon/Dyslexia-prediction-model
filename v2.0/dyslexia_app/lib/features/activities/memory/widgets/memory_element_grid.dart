import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/widgets.dart';

/// Teclado de elementos (letras y números) con OptionTile grandes y tocables.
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

  static const double _tileSize = 84;
  static const double _tileFontSize = 32;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.md,
      alignment: WrapAlignment.center,
      children: [
        for (final element in elements)
          OptionTile(
            text: element,
            width: _tileSize,
            height: _tileSize,
            fontSize: _tileFontSize,
            accent: AppColors.activityMemory,
            state:
                enabled ? OptionTileState.idle : OptionTileState.disabled,
            onTap: enabled ? () => onElementTap(element) : null,
          ),
      ],
    );
  }
}
