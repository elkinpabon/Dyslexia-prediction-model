import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/widgets.dart';

/// Tarjeta de resultado tras enviar la respuesta: palabra correcta,
/// respuesta del niño y porcentaje de precisión.
class DictationResultCard extends StatelessWidget {
  final String targetWord;
  final String userInput;
  final double accuracy;
  final bool isSuccess;

  const DictationResultCard({
    super.key,
    required this.targetWord,
    required this.userInput,
    required this.accuracy,
    required this.isSuccess,
  });

  static const double _iconSize = 44;
  static const double _fillAlpha = 0.10;
  static const double _borderAlpha = 0.5;
  static const double _borderWidth = 2;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    final tone = isSuccess ? AppColors.success : AppColors.warning;

    return FadeSlideIn(
      child: Container(
        width: double.infinity,
        padding: AppSpacing.card,
        decoration: BoxDecoration(
          color: tone.withValues(alpha: _fillAlpha),
          borderRadius: AppRadius.lgAll,
          border: Border.all(
            color: tone.withValues(alpha: _borderAlpha),
            width: _borderWidth,
          ),
        ),
        child: Column(
          children: [
            Icon(
              isSuccess
                  ? Icons.check_circle_rounded
                  : Icons.error_outline_rounded,
              size: _iconSize,
              color: tone,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Palabra correcta: $targetWord',
              textAlign: TextAlign.center,
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Tu respuesta: $userInput',
              textAlign: TextAlign.center,
              style: textTheme.titleMedium?.copyWith(
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Precisión: ${(accuracy * 100).toStringAsFixed(0)}%',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: tone,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
