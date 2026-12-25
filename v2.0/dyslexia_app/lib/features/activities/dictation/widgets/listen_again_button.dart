import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/widgets.dart';

/// Botón grande y amigable para volver a escuchar la palabra dictada.
class ListenAgainButton extends StatelessWidget {
  final VoidCallback? onTap;

  /// Versión baja para cuando el teclado deja poco alto libre.
  final bool dense;

  const ListenAgainButton({super.key, this.onTap, this.dense = false});

  static const double _iconSize = 36;
  static const double _fontSize = 20;
  static const double _denseIconSize = 28;
  static const double _denseFontSize = 16;

  @override
  Widget build(BuildContext context) {
    const accent = AppColors.activityDictation;
    final compact = context.isCompactLandscape;
    return TapScale(
      onTap: onTap,
      child: Container(
        padding: compact
            ? EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: dense ? AppSpacing.sm : AppSpacing.lg,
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
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.volume_up_rounded,
              color: Colors.white,
              size: dense ? _denseIconSize : _iconSize,
            ),
            const SizedBox(width: AppSpacing.md),
            Flexible(
              child: Text(
                'Escuchar de nuevo',
                textAlign: TextAlign.center,
                maxLines: dense ? 1 : null,
                overflow: dense ? TextOverflow.ellipsis : null,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: dense ? _denseFontSize : _fontSize,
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
