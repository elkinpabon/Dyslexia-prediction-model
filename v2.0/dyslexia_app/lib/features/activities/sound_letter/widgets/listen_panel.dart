import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/widgets.dart';

/// Panel de escucha: invita al niño a oír el fonema y permite repetirlo.
class ListenPanel extends StatelessWidget {
  final Color accent;
  final VoidCallback onRepeat;

  const ListenPanel({super.key, required this.accent, required this.onRepeat});

  static const double _iconCircleSize = 96;
  static const double _iconSize = 48;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final compact = context.isCompactLandscape;
    final circle = compact ? 64.0 : _iconCircleSize;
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
          Container(
            width: circle,
            height: circle,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppColors.gradientOf(accent),
              boxShadow: AppShadows.high(accent),
            ),
            child: Icon(
              Icons.hearing_rounded,
              size: compact ? 34 : _iconSize,
              color: Colors.white,
            ),
          ),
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
