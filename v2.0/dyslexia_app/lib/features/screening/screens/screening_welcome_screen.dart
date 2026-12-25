import 'package:flutter/material.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../../../shared/widgets/feedback/teacher_help_button.dart';
import 'screening_test_screen.dart';

/// Pantalla de bienvenida que aparece ANTES de iniciar el test de cribado.
/// Presenta al niño qué va a pasar, en grande y amigable.
class ScreeningWelcomeScreen extends StatelessWidget {
  final String userId;
  final String childId;

  const ScreeningWelcomeScreen({
    super.key,
    required this.userId,
    required this.childId,
  });

  static const double _maxWidth = 720;

  void _continueToTest(BuildContext context) {
    context.replaceScreen(
      ScreeningTestScreen(userId: userId, childId: childId),
    );
  }

  @override
  Widget build(BuildContext context) {
    // En celular los pasos van de dos en dos para acortar la pantalla.
    final compact = context.isCompactLandscape;
    Widget step(int index) => FadeSlideIn.staggered(
      index: index + 1,
      child: _InstructionStep(step: _steps[index]),
    );

    return AppScaffold(
      accent: AppColors.screening,
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: AppSpacing.screen,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _maxWidth),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          AppButton.ghost(
                            label: 'Volver',
                            icon: Icons.arrow_back_rounded,
                            color: AppColors.screening,
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                          const TeacherHelpButton(topic: TeacherHelp.screening),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      // Héroe con la identidad del test de cribado.
                      FadeSlideIn(
                        child: GradientCard(
                          gradient: AppColors.screeningGradient,
                          shadowColor: AppColors.screening,
                          child: Row(
                            children: [
                              Container(
                                width: 88,
                                height: 88,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white.withValues(alpha: 0.2),
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 3,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.celebration_rounded,
                                  size: 46,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xxl),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '¡Bienvenido!',
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineMedium
                                          ?.copyWith(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                    Text(
                                      'Evaluación de habilidades de lectura y audición',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyLarge
                                          ?.copyWith(
                                            color: Colors.white.withValues(
                                              alpha: 0.9,
                                            ),
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxl),
                      // Pasos con iconos, con entrada escalonada.
                      if (compact)
                        for (var i = 0; i < _steps.length; i += 2)
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.md,
                            ),
                            child: IntrinsicHeight(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(child: step(i)),
                                  const SizedBox(width: AppSpacing.md),
                                  Expanded(
                                    child: i + 1 < _steps.length
                                        ? step(i + 1)
                                        : const SizedBox(),
                                  ),
                                ],
                              ),
                            ),
                          )
                      else
                        for (var i = 0; i < _steps.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.lg,
                            ),
                            child: step(i),
                          ),
                      FadeSlideIn.staggered(
                        index: _steps.length + 1,
                        child: const StatusBanner(
                          type: StatusBannerType.info,
                          message:
                              'Asegúrate de tener el volumen activado para escuchar mejor',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Siempre a la vista: no hay que deslizar para poder empezar.
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xxl,
              AppSpacing.sm,
              AppSpacing.xxl,
              AppSpacing.lg,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _maxWidth),
              child: AppButton(
                label: 'Continuar',
                icon: Icons.arrow_forward_rounded,
                color: AppColors.screening,
                size: compact ? AppButtonSize.medium : AppButtonSize.large,
                expanded: true,
                onPressed: () => _continueToTest(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepData {
  final IconData icon;
  final String title;
  final String description;
  final Color color;

  const _StepData(this.icon, this.title, this.description, this.color);
}

const List<_StepData> _steps = [
  _StepData(
    Icons.timer_rounded,
    '32 tareas breves',
    'Aproximadamente 15 minutos',
    AppColors.info,
  ),
  _StepData(
    Icons.check_circle_rounded,
    'Sin presión',
    'Responde por tu cuenta. Si una tarea es difícil, sigue intentándolo.',
    AppColors.success,
  ),
  _StepData(
    Icons.volume_up_rounded,
    'Escucha disponible',
    'Puedes repetir las instrucciones cuando quieras',
    AppColors.warning,
  ),
  _StepData(
    Icons.favorite_rounded,
    'Haz tu mejor esfuerzo',
    'Cada respuesta cuenta, así que tómate tu tiempo',
    AppColors.activityMemory,
  ),
];

class _InstructionStep extends StatelessWidget {
  final _StepData step;

  const _InstructionStep({required this.step});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppColors.gradientOf(step.color),
              boxShadow: AppShadows.medium(step.color),
            ),
            child: Icon(step.icon, color: Colors.white, size: 30),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  step.title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  step.description,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: context.colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
