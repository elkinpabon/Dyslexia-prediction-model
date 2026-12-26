import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/widgets.dart';

/// Panel de escucha: Lumi dice el sonido y lo repite al tocarla.
class ListenPanel extends StatelessWidget {
  final Color accent;
  final VoidCallback onRepeat;

  const ListenPanel({super.key, required this.accent, required this.onRepeat});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final compact = context.isCompactLandscape;
    final gap = compact ? AppSpacing.md : AppSpacing.xl;

    return Container(
      padding: compact ? const EdgeInsets.all(AppSpacing.md) : AppSpacing.card,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: accent.withValues(alpha: 0.35), width: 2),
        boxShadow: AppShadows.low(accent),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          TalkingLumi(size: compact ? 84 : 140, onTap: onRepeat),
          SizedBox(height: gap),
          Text(
            'Escucha el sonido',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            '¿Qué letra corresponde al sonido?',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.textSecondary,
            ),
          ),
          SizedBox(height: gap),
          AppButton(
            label: 'Repetir sonido',
            icon: Icons.volume_up_rounded,
            color: accent,
            size: compact ? AppButtonSize.medium : AppButtonSize.large,
            onPressed: onRepeat,
          ),
        ],
      ),
    );
  }
}
