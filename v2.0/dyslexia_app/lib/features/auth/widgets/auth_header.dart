import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Branding de las pantallas de autenticación: logo con gradiente de marca,
/// nombre de la app, tagline y chips para docentes, familias y niños.
class AuthHeader extends StatelessWidget {
  /// En layouts angostos reduce el tamaño del logo.
  final bool compact;

  const AuthHeader({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final logoSize = compact ? 84.0 : 112.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: logoSize + 44,
          height: logoSize + 16,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                left: 2,
                top: 4,
                child: _SparkleBadge(
                  icon: Icons.auto_awesome_rounded,
                  color: AppColors.warning,
                  size: compact ? 26 : 30,
                ),
              ),
              Positioned(
                right: 4,
                bottom: 6,
                child: _SparkleBadge(
                  icon: Icons.star_rounded,
                  color: AppColors.secondary,
                  size: compact ? 28 : 34,
                ),
              ),
              Container(
                width: logoSize,
                height: logoSize,
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  borderRadius: BorderRadius.circular(logoSize * 0.30),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.35),
                    width: 2,
                  ),
                  boxShadow: AppShadows.high(AppColors.primary),
                ),
                child: Center(
                  child: Icon(
                    Icons.auto_stories_rounded,
                    color: Colors.white,
                    size: logoSize * 0.52,
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: compact ? AppSpacing.md : AppSpacing.lg),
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
          style: textTheme.headlineLarge?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
          ),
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
        const SizedBox(height: AppSpacing.md),
        const Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            _AudienceChip(
              icon: Icons.family_restroom_rounded,
              label: 'Para docentes y tutores',
              color: AppColors.primary,
            ),
            _AudienceChip(
              icon: Icons.toys_rounded,
              label: 'Aprender jugando',
              color: AppColors.secondary,
            ),
          ],
        ),
      ],
    );
  }
}

class _SparkleBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;

  const _SparkleBadge({
    required this.icon,
    required this.color,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -0.12,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2.5),
          boxShadow: AppShadows.medium(color),
        ),
        child: Icon(icon, color: Colors.white, size: size * 0.56),
      ),
    );
  }
}

/// Chip que aclara la audiencia o el enfoque lúdico de la app.
class _AudienceChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _AudienceChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: AppRadius.pillAll,
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: AppSpacing.xs + 2),
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: Theme.of(context).brightness == Brightness.dark
                    ? AppColors.primaryLight
                    : color,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
