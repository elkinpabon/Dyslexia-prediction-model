import 'package:flutter/material.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/feedback/teacher_help_button.dart';
import '../models/lumi_script.dart';
import '../widgets/lumi_page.dart';
import '../widgets/screening_stage.dart';
import 'screening_test_screen.dart';

/// Lumi recibe al niño y le cuenta qué van a hacer juntos.
class ScreeningWelcomeScreen extends StatelessWidget {
  final String userId;
  final String childId;

  const ScreeningWelcomeScreen({
    super.key,
    required this.userId,
    required this.childId,
  });

  @override
  Widget build(BuildContext context) {
    return LumiPage(
      accent: AppColors.primary,
      top: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          0,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            SceneBackButton(
              onBack: () => Navigator.of(context).pop(),
              label: 'Volver',
            ),
            const TeacherHelpButton(topic: TeacherHelp.screening),
          ],
        ),
      ),
      title: 'El viaje de Lumi',
      speech: LumiScript.greeting,
      extra: const _Steps(),
      actionLabel: '¡Vamos!',
      onAction: () => context.replaceScreen(
        ScreeningTestScreen(userId: userId, childId: childId),
      ),
    );
  }
}

/// Qué se hace en cada parada, en tres dibujos.
class _Steps extends StatelessWidget {
  const _Steps();

  @override
  Widget build(BuildContext context) {
    final compact = context.isCompactLandscape;
    final colors = context.colors;
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: compact ? AppSpacing.md : AppSpacing.xxl,
      runSpacing: AppSpacing.md,
      children: [
        for (final (icon, label, color) in const [
          (Icons.volume_up_rounded, 'Sube el volumen', AppColors.info),
          (
            Icons.visibility_rounded,
            'Mira y escucha',
            AppColors.activityVisual,
          ),
          (Icons.touch_app_rounded, 'Toca tu respuesta', AppColors.secondary),
        ])
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? AppSpacing.md : AppSpacing.xxl,
              vertical: compact ? AppSpacing.sm : AppSpacing.lg,
            ),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: AppRadius.pillAll,
              border: Border.all(color: color, width: 2),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: color, size: compact ? 24 : 34),
                const SizedBox(width: AppSpacing.md),
                Text(
                  label,
                  style: compact
                      ? Theme.of(context).textTheme.titleSmall
                      : Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
          ),
      ],
    );
  }
}
