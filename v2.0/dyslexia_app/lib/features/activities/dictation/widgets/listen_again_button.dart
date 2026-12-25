import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/widgets.dart';

/// Botón grande y amigable para volver a escuchar la palabra dictada.
class ListenAgainButton extends StatelessWidget {
  final VoidCallback? onTap;

  const ListenAgainButton({super.key, this.onTap});

  static const double _iconSize = 36;
  static const double _fontSize = 20;

  @override
  Widget build(BuildContext context) {
    const accent = AppColors.activityDictation;
    final compact = context.isCompactLandscape;
    return TapScale(
      onTap: onTap,
      child: Container(
        padding: compact
            ? const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.lg,
              )
            : const EdgeInsets.symmetric(
                horizontal: AppSpacing.xxxl,
                vertical: AppSpacing.xl,
              ),
        decoration: BoxDecoration(
          gradient: AppColors.gradientOf(accent),
          borderRadius: AppRadius.xlAll,
          boxShadow: AppShadows.high(accent),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.volume_up_rounded, color: Colors.white, size: _iconSize),
            SizedBox(width: AppSpacing.md),
            Flexible(
              child: Text(
                'Escuchar de nuevo',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: _fontSize,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
