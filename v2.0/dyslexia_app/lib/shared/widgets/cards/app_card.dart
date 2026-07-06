import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../animations/tap_scale.dart';

/// Card estándar de superficie: borde sutil + sombra baja + radio grande.
///
/// Si recibe [onTap] añade feedback de escala.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final BorderRadius? borderRadius;

  const AppCard({
    super.key,
    required this.child,
    this.padding = AppSpacing.card,
    this.onTap,
    this.color,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final card = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? colors.surface,
        borderRadius: borderRadius ?? AppRadius.lgAll,
        border: Border.all(color: colors.border),
        boxShadow: AppShadows.low(Colors.black),
      ),
      child: child,
    );
    if (onTap == null) return card;
    return TapScale(onTap: onTap, child: card);
  }
}

/// Card "hero" con gradiente de color: usada para accesos principales
/// (test de cribado, juegos) y cabeceras de actividad.
class GradientCard extends StatelessWidget {
  final Widget child;
  final Gradient gradient;
  final Color shadowColor;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  const GradientCard({
    super.key,
    required this.child,
    required this.gradient,
    required this.shadowColor,
    this.padding = AppSpacing.card,
    this.onTap,
  });

  /// Construye el gradiente automáticamente desde un color base.
  GradientCard.fromColor({
    super.key,
    required this.child,
    required Color color,
    this.padding = AppSpacing.card,
    this.onTap,
  })  : gradient = AppColors.gradientOf(color),
        shadowColor = color;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: padding,
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: AppRadius.lgAll,
        boxShadow: AppShadows.high(shadowColor),
      ),
      child: child,
    );
    if (onTap == null) return card;
    return TapScale(onTap: onTap, child: card);
  }
}
