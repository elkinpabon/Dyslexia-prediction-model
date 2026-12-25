import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Branding de las pantallas de autenticación: logo con gradiente de marca,
/// nombre de la app y lema. Sin adornos: el protagonista es el formulario.
class AuthHeader extends StatelessWidget {
  /// En layouts angostos reduce el tamaño del logo.
  final bool compact;

  const AuthHeader({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final logoSize = compact ? 76.0 : 108.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: logoSize,
          height: logoSize,
          decoration: BoxDecoration(
            gradient: AppColors.primaryGradient,
            borderRadius: BorderRadius.circular(logoSize * 0.30),
            boxShadow: AppShadows.high(AppColors.primary),
          ),
          child: Icon(
            Icons.auto_stories_rounded,
            color: Colors.white,
            size: logoSize * 0.52,
          ),
        ),
        SizedBox(height: compact ? AppSpacing.md : AppSpacing.xl),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: 'Dyslexia',
                style: TextStyle(color: colors.textPrimary),
              ),
              TextSpan(
                text: 'App',
                style: TextStyle(
                  color: isDark ? AppColors.primaryLight : AppColors.primary,
                ),
              ),
            ],
          ),
          textAlign: TextAlign.center,
          style: (compact ? textTheme.headlineMedium : textTheme.headlineLarge)
              ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 0.8),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Cribado orientativo y práctica',
          textAlign: TextAlign.center,
          style: textTheme.bodyLarge?.copyWith(
            color: colors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
