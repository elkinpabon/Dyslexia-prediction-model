import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import 'kids_mascot.dart';

/// Lumi con la consigna del juego en su globo. Mueve la boca mientras suena
/// la voz y, al tocarla, repite la frase.
class LumiSays extends StatelessWidget {
  final String text;
  final MascotMood mood;
  final VoidCallback? onTap;

  const LumiSays({
    super.key,
    required this.text,
    this.mood = MascotMood.happy,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final compact = context.isCompactLandscape;
    final textTheme = Theme.of(context).textTheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        TalkingLumi(size: compact ? 64 : 116, mood: mood, onTap: onTap),
        const SizedBox(width: AppSpacing.xs),
        Flexible(
          child: MascotBubble(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? AppSpacing.md : AppSpacing.xl,
              vertical: compact ? AppSpacing.sm : AppSpacing.md,
            ),
            child: AnimatedSwitcher(
              duration: AppMotion.base,
              child: Text(
                text,
                key: ValueKey(text),
                style: (compact ? textTheme.titleMedium : textTheme.titleLarge)
                    ?.copyWith(
                      color: context.colors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
