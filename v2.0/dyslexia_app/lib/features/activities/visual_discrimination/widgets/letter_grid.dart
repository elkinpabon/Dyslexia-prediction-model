import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/widgets.dart';
import '../logic/visual_discrimination_logic.dart';

/// Grid cuadrado de letras tocables construido con [OptionTile].
///
/// Cada celda refleja su estado: reposo, acierto (verde) o error (rojo).
class LetterGrid extends StatelessWidget {
  final VisualRoundSpec spec;
  final Set<int> selectedIndices;
  final Color accent;
  final ValueChanged<int> onLetterTap;

  const LetterGrid({
    super.key,
    required this.spec,
    required this.selectedIndices,
    required this.accent,
    required this.onLetterTap,
  });

  /// Tamaño de letra según densidad del grid (grande para niños).
  double _fontSizeFor(int gridSize) {
    switch (gridSize) {
      case 3:
        return 44;
      case 4:
        return 36;
      case 5:
        return 28;
      default:
        return 22;
    }
  }

  OptionTileState _stateFor(int index) {
    if (!selectedIndices.contains(index)) return OptionTileState.idle;
    return spec.correctIndices.contains(index)
        ? OptionTileState.correct
        : OptionTileState.incorrect;
  }

  @override
  Widget build(BuildContext context) {
    final fontSize = _fontSizeFor(spec.gridSize);

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = spec.gridSize;
        final minWidth = columns * 48 + (columns - 1) * AppSpacing.sm;
        final width = constraints.maxHeight.clamp(
          minWidth.clamp(0, constraints.maxWidth),
          constraints.maxWidth,
        );
        return Center(
          child: SizedBox(width: width.toDouble(), child: _buildGrid(fontSize)),
        );
      },
    );
  }

  Widget _buildGrid(double fontSize) {
    return GridView.builder(
      shrinkWrap: true,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: spec.gridSize,
        mainAxisSpacing: AppSpacing.sm,
        crossAxisSpacing: AppSpacing.sm,
        childAspectRatio: 1,
      ),
      itemCount: spec.letters.length,
      itemBuilder: (context, index) {
        return OptionTile(
          text: spec.letters[index].toUpperCase(),
          fontSize: fontSize,
          accent: accent,
          state: _stateFor(index),
          onTap: () => onLetterTap(index),
        );
      },
    );
  }
}
