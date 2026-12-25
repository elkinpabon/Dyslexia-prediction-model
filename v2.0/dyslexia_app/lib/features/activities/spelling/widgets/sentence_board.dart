import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/widgets.dart';
import '../logic/speed_rounds_logic.dart';

/// Tablero con la frase de la ronda: cada palabra es un [OptionTile]
/// tocable. Tras enviar la respuesta muestra la corrección:
/// verde = error encontrado, rojo = error no visto,
/// naranja = palabra correcta marcada por equivocación.
class SentenceBoard extends StatelessWidget {
  final SpellingSentence sentence;
  final Set<int> tappedIndices;
  final bool submitted;
  final Color accent;
  final ValueChanged<int> onWordTap;

  const SentenceBoard({
    super.key,
    required this.sentence,
    required this.tappedIndices,
    required this.submitted,
    required this.accent,
    required this.onWordTap,
  });

  static const double _wordFontSize = 30;

  (OptionTileState, Color) _visualFor(int index) {
    final isTapped = tappedIndices.contains(index);
    final isError = sentence.errorIndices.contains(index);

    if (!submitted) {
      return (
        isTapped ? OptionTileState.selected : OptionTileState.idle,
        accent,
      );
    }
    if (isError && isTapped) {
      // Error identificado correctamente.
      return (OptionTileState.correct, accent);
    }
    if (isError && !isTapped) {
      // Error no identificado.
      return (OptionTileState.incorrect, accent);
    }
    if (!isError && isTapped) {
      // Falso positivo: palabra correcta marcada.
      return (OptionTileState.selected, AppColors.warning);
    }
    // Palabra correcta sin marcar: se mantiene legible en reposo.
    return (OptionTileState.idle, accent);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final compact = context.isCompactLandscape;

    return Container(
      padding: compact ? const EdgeInsets.all(AppSpacing.md) : AppSpacing.card,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: accent.withValues(alpha: 0.35), width: 2),
        boxShadow: AppShadows.low(accent),
      ),
      child: Center(
        child: Wrap(
          spacing: compact ? AppSpacing.sm : AppSpacing.md,
          runSpacing: compact ? AppSpacing.sm : AppSpacing.md,
          alignment: WrapAlignment.center,
          children: [
            for (int index = 0; index < sentence.words.length; index++)
              Builder(
                builder: (context) {
                  final (state, tileAccent) = _visualFor(index);
                  // Sin esto cada palabra se estira a todo el ancho y la
                  // frase deja de leerse como una frase.
                  return IntrinsicWidth(
                    child: OptionTile(
                      text: sentence.words[index],
                      fontSize: compact ? 24 : _wordFontSize,
                      padding: compact
                          ? const EdgeInsets.symmetric(
                              horizontal: AppSpacing.lg,
                              vertical: AppSpacing.md,
                            )
                          : const EdgeInsets.symmetric(
                              horizontal: AppSpacing.xl,
                              vertical: AppSpacing.lg,
                            ),
                      accent: tileAccent,
                      state: state,
                      onTap: submitted ? null : () => onWordTap(index),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
