import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../animations/tap_scale.dart';

/// Botón grande de juguete, con canto inferior, para empezar o continuar una
/// actividad. Ocupa todo el ancho y encoge su texto antes que salirse.
class PlayButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;

  /// Color del relleno; el canto se calcula a partir de él.
  final Color color;
  final Color foreground;
  final IconData icon;
  final double height;

  const PlayButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.color = Colors.white,
    this.foreground = AppColors.primaryDark,
    this.icon = Icons.play_arrow_rounded,
    this.height = 68,
  });

  static const double _edge = 6;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onPressed != null,
      child: TapScale(
        onTap: onPressed,
        pressedScale: 0.95,
        child: Container(
          width: double.infinity,
          height: height,
          padding: const EdgeInsets.only(bottom: _edge),
          decoration: BoxDecoration(
            color: Color.lerp(color, Colors.black, 0.22),
            borderRadius: AppRadius.pillAll,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color,
              borderRadius: AppRadius.pillAll,
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: height * 0.56,
                    height: height * 0.56,
                    decoration: BoxDecoration(
                      color: foreground,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: color, size: height * 0.42),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Text(
                    label,
                    style: TextStyle(
                      color: foreground,
                      fontSize: height * 0.32,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
