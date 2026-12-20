import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Branding de las pantallas de autenticación: logo con gradiente de marca,
/// nombre de la app, tagline y chip de audiencia (padres/tutores).
class AuthHeader extends StatelessWidget {
  /// En layouts angostos reduce el tamaño del logo.
  final bool compact;

  const AuthHeader({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    final logoSize = compact ? 76.0 : 108.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: logoSize,
          height: logoSize,
          decoration: BoxDecoration(
            gradient: AppColors.primaryGradient,
            borderRadius: AppRadius.xlAll,
            boxShadow: AppShadows.high(AppColors.primary),
          ),
          child: Icon(
            Icons.psychology_alt,
            color: Colors.white,
            size: logoSize * 0.55,
          ),
        ),
        const SizedBox(height: AppSpacing.xxl),
        Text(
          'DyslexiaApp',
          textAlign: TextAlign.center,
          style: textTheme.headlineLarge?.copyWith(
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Cribado orientativo y práctica',
          textAlign: TextAlign.center,
          style: textTheme.bodyLarge?.copyWith(
            color: colors.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        const _AudienceChip(),
      ],
    );
  }
}

/// Chip que aclara que el acceso es para adultos responsables.
class _AudienceChip extends StatelessWidget {
  const _AudienceChip();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.1),
        borderRadius: AppRadius.pillAll,
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.family_restroom_rounded,
            size: 18,
            color: AppColors.primary,
          ),
          const SizedBox(width: AppSpacing.sm),
          Flexible(
            child: Text(
              'Para docentes y tutores',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
