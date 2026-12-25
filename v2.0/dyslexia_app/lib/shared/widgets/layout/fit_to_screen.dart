import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Ajusta el contenido al espacio disponible: si aun así no cabe, lo reduce
/// entero en lugar de dejar opciones fuera de la pantalla.
class FitToScreen extends StatelessWidget {
  final Widget child;

  const FitToScreen({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SizedBox(
        width: constraints.maxWidth,
        height: constraints.maxHeight,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: constraints.maxWidth,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Reparto de casillas cuadradas en un espacio dado.
///
/// En una tablet una cuadrícula de 6×6 cabe tal cual; en un celular
/// horizontal hay poco alto, así que las mismas 36 casillas se reparten en
/// más columnas y menos filas para que sigan siendo tocables.
class GridFit {
  final int columns;
  final int rows;

  /// Lado de cada casilla.
  final double cell;
  final double spacing;

  const GridFit._(this.columns, this.rows, this.cell, this.spacing);

  double get width => columns * cell + (columns - 1) * spacing;
  double get height => rows * cell + (rows - 1) * spacing;

  /// Elige las columnas que dejan la casilla más grande sin salirse de
  /// [space]. A igualdad, gana la disposición con menos columnas.
  static GridFit best({
    required int count,
    required Size space,
    required double spacing,
    int minColumns = 1,
    double maxCell = double.infinity,
  }) {
    final first = math.max(1, minColumns);
    var best = GridFit._(
      first,
      math.max(1, (count / first).ceil()),
      0,
      spacing,
    );
    for (var columns = first; columns <= math.max(first, count); columns++) {
      final rows = math.max(1, (count / columns).ceil());
      final byWidth = (space.width - (columns - 1) * spacing) / columns;
      final byHeight = (space.height - (rows - 1) * spacing) / rows;
      final cell = math.min(maxCell, math.min(byWidth, byHeight));
      if (cell > best.cell + 0.5) {
        best = GridFit._(columns, rows, cell, spacing);
      }
    }
    return best;
  }
}
