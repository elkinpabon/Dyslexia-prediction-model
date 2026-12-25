import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Tarjeta contenedora de los formularios de autenticación:
/// icono, título, subtítulo y contenido, con bordes redondeados y sombra
/// suave de marca.
///
/// Sin [icon] ni [subtitle] queda solo el título, alineado a la izquierda:
/// es la versión ligera que usa el inicio de sesión.
class AuthCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget child;
  final IconData? icon;

  const AuthCard({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.icon = Icons.auto_stories_rounded,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: EdgeInsets.all(icon == null ? AppSpacing.xl : AppSpacing.xxl),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.xlAll,
        border: Border.all(
          color: AppColors.primary.withValues(alpha: isDark ? 0.35 : 0.14),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: isDark ? 0.20 : 0.14),
            blurRadius: 34,
            offset: const Offset(0, 16),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.18 : 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (icon != null) ...[
            Align(
              alignment: Alignment.center,
              child: Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  borderRadius: BorderRadius.circular(19),
                  boxShadow: AppShadows.medium(AppColors.primary),
                ),
                child: Icon(icon, color: Colors.white, size: 30),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
          Text(
            title,
            textAlign: icon == null ? TextAlign.start : TextAlign.center,
            style:
                (icon == null
                        ? textTheme.headlineSmall
                        : textTheme.headlineMedium)
                    ?.copyWith(fontWeight: FontWeight.w800),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              subtitle!,
              textAlign: icon == null ? TextAlign.start : TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ],
          SizedBox(height: icon == null ? AppSpacing.lg : AppSpacing.xxl),
          child,
        ],
      ),
    );
  }
}
