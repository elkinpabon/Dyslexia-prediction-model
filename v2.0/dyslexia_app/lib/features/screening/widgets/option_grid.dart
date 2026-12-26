import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import 'letter_cell.dart';

/// Cuatro respuestas iguales en dos filas. Se apagan mientras [onPick] es
/// null: primero hay que escuchar.
class OptionGrid extends StatelessWidget {
  final List<String> options;
  final Color accent;
  final double width;
  final double height;
  final double fontSize;
  final ValueChanged<String>? onPick;

  const OptionGrid({
    super.key,
    required this.options,
    required this.accent,
    required this.width,
    required this.height,
    required this.fontSize,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width * 2 + AppSpacing.lg,
    child: Wrap(
      spacing: AppSpacing.lg,
      runSpacing: AppSpacing.lg,
      children: [
        for (final option in options)
          LetterCell(
            text: option,
            accent: accent,
            width: width,
            height: height,
            fontSize: fontSize,
            onTap: onPick == null ? null : () => onPick!(option),
          ),
      ],
    ),
  );
}
