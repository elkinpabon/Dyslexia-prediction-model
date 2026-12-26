import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

/// Fila de casillas que refleja la secuencia que el niño va reproduciendo.
///
/// Casillas vacías muestran «?»; las llenas se pintan verde/rojo según
/// coincidan con la posición correspondiente de la secuencia objetivo.
class MemorySlotRow extends StatelessWidget {
  final List<String> target;
  final List<String> user;

  /// Casillas más grandes, para tableta.
  final bool large;

  const MemorySlotRow({
    super.key,
    required this.target,
    required this.user,
    this.large = false,
  });

  static const double _slotSize = 56;
  static const double _fillAlpha = 0.15;
  static const double _borderWidth = 2;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final slot = large ? 76.0 : _slotSize;
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      alignment: WrapAlignment.center,
      children: List.generate(target.length, (i) {
        final filled = i < user.length;
        final correct = filled && user[i] == target[i];

        final Color border;
        final Color fill;
        final Color fg;
        if (!filled) {
          border = colors.border;
          fill = colors.surfaceAlt;
          fg = colors.textSecondary;
        } else if (correct) {
          border = AppColors.success;
          fill = AppColors.success.withValues(alpha: _fillAlpha);
          fg = AppColors.success;
        } else {
          border = AppColors.error;
          fill = AppColors.error.withValues(alpha: _fillAlpha);
          fg = AppColors.error;
        }

        return AnimatedContainer(
          duration: AppMotion.base,
          curve: AppMotion.standard,
          width: slot,
          height: slot,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: AppRadius.smAll,
            border: Border.all(color: border, width: _borderWidth),
          ),
          child: Text(
            filled ? user[i] : '?',
            style: TextStyle(
              fontSize: slot * 0.43,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
        );
      }),
    );
  }
}
