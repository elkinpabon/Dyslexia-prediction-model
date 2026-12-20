import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Fila "pregunta + acción" para alternar entre login y registro.
class AuthLinkRow extends StatelessWidget {
  final String question;
  final String actionLabel;
  final VoidCallback? onTap;

  const AuthLinkRow({
    super.key,
    required this.question,
    required this.actionLabel,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.sm,
      children: [
        Text(question, style: textTheme.bodyMedium),
        AnimatedOpacity(
          duration: AppMotion.fast,
          opacity: onTap == null ? 0.55 : 1,
          child: TextButton(
            onPressed: onTap,
            child: Text(
              actionLabel,
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.bold,
                decoration: TextDecoration.underline,
                decorationColor: AppColors.primary,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
