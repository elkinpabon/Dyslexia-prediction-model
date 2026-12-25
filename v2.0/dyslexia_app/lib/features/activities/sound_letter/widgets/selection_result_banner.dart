import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

/// Banner de resultado tras seleccionar una letra: confirma el acierto
/// o muestra cuál era la letra correcta.
class SelectionResultBanner extends StatelessWidget {
  final bool correct;
  final String selectedLetter;
  final String targetLetter;

  const SelectionResultBanner({
    super.key,
    required this.correct,
    required this.selectedLetter,
    required this.targetLetter,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Al fallar, naranja y una pista: se entiende sin el rojo de un error.
    final color = correct ? AppColors.success : AppColors.warning;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xl,
        vertical: AppSpacing.lg,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: color, width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            correct ? Icons.star_rounded : Icons.tips_and_updates_rounded,
            size: 32,
            color: color,
          ),
          const SizedBox(width: AppSpacing.md),
          Flexible(
            child: Text(
              correct
                  ? '¡Correcto! Es la letra $targetLetter'
                  : '¡Casi! Era la letra $targetLetter, tocaste $selectedLetter',
              style: theme.textTheme.titleMedium?.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
