import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';

/// Marca de las pantallas de autenticación: logo, nombre y el saludo de Lumi.
class AuthHeader extends StatelessWidget {
  /// Reduce los tamaños en pantallas bajas o angostas.
  final bool compact;

  const AuthHeader({super.key, this.compact = false});

  static const String slogan = 'Cada letra es una nueva aventura';

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final small = compact || context.isCompactLandscape;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppLogo(size: small ? 60 : 92),
              SizedBox(width: small ? AppSpacing.md : AppSpacing.lg),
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
                        color: isDark
                            ? AppColors.primaryLight
                            : AppColors.primary,
                      ),
                    ),
                  ],
                ),
                style:
                    (small ? textTheme.headlineMedium : textTheme.displaySmall)
                        ?.copyWith(fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
        SizedBox(height: small ? AppSpacing.md : AppSpacing.xxl),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            KidsMascot(size: small ? 88 : 168, mood: MascotMood.cheer),
            const SizedBox(width: AppSpacing.xs),
            Flexible(
              child: MascotBubble(
                child: Text(
                  slogan,
                  style:
                      (small ? textTheme.titleMedium : textTheme.headlineSmall)
                          ?.copyWith(
                            color: colors.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
