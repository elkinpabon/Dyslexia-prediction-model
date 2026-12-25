import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/widgets.dart';
import '../logic/visual_discrimination_logic.dart';

/// Letras tocables construidas con [OptionTile], siempre completas en
/// pantalla.
///
/// En tablet la cuadrícula es cuadrada. En un celular horizontal las mismas
/// letras se reparten en más columnas y menos filas: así ninguna queda fuera
/// de la pantalla ni se vuelve demasiado pequeña para tocarla.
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
    return LayoutBuilder(
      builder: (context, constraints) {
        final fit = GridFit.best(
          count: spec.letters.length,
          space: constraints.biggest,
          spacing: AppSpacing.sm,
          minColumns: spec.gridSize,
        );
        // La letra nunca supera la mitad de su casilla.
        final fontSize = math.min(_fontSizeFor(spec.gridSize), fit.cell * 0.5);
        return Center(
          child: SizedBox(
            width: fit.width,
            height: fit.height,
            child: GridView.builder(
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              // El borde resaltado de las casillas de la orilla no se corta.
              clipBehavior: Clip.none,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: fit.columns,
                mainAxisSpacing: AppSpacing.sm,
                crossAxisSpacing: AppSpacing.sm,
                childAspectRatio: 1,
              ),
              itemCount: spec.letters.length,
              itemBuilder: (context, index) {
                return OptionTile(
                  text: spec.letters[index].toUpperCase(),
                  fontSize: fontSize,
                  padding: EdgeInsets.zero,
                  accent: accent,
                  state: _stateFor(index),
                  onTap: () => onLetterTap(index),
                );
              },
            ),
          ),
        );
      },
    );
  }
}
