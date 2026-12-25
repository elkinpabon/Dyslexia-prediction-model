import 'package:flutter/material.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../../home/widgets/floating_home_nav.dart';

/// Espacio de trabajo para cuentas con rol docente.
///
/// Reúne los accesos de gestión escolar, empezando por el seguimiento de
/// estudiantes y la gestión de perfiles.
class TeacherProfileScreen extends StatelessWidget {
  const TeacherProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final isTeacher = currentUserIsTeacher();

    return AppScaffold(
      body: Stack(
        children: [
          Column(
            children: [
              const ScreenHeader(
                title: 'Perfil docente',
                subtitle: 'Aulas, estudiantes y seguimiento',
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.xxl,
                    0,
                    AppSpacing.xxl,
                    104,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FadeSlideIn(
                            child: GradientCard(
                              gradient: AppColors.primaryGradient,
                              shadowColor: AppColors.primary,
                              child: Row(
                                children: [
                                  Container(
                                    width: 56,
                                    height: 56,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.2,
                                      ),
                                      borderRadius: AppRadius.lgAll,
                                    ),
                                    child: const Icon(
                                      Icons.school_rounded,
                                      color: Colors.white,
                                      size: 30,
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.lg),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Tu espacio docente',
                                          style: theme.textTheme.titleLarge
                                              ?.copyWith(color: Colors.white),
                                        ),
                                        const SizedBox(height: AppSpacing.xs),
                                        Text(
                                          'Organiza tus aulas, acompaña el '
                                          'progreso de tus estudiantes y '
                                          'asigna actividades de práctica.',
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(color: Colors.white),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          if (!isTeacher) ...[
                            AppCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Modo docente desactivado',
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    'Actívalo para crear aulas y gestionar '
                                    'estudiantes desde este perfil.',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: colors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.md),
                                  AppButton(
                                    label: 'Activar modo docente',
                                    icon: Icons.school_outlined,
                                    onPressed: () => Navigator.pushNamed(
                                      context,
                                      AppRoutes.learning,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                          ],
                          FadeSlideIn.staggered(
                            index: 1,
                            child: _TeacherAction(
                              icon: Icons.fact_check_outlined,
                              color: AppColors.secondary,
                              title: 'Seguimiento de estudiantes',
                              subtitle:
                                  'Asigna actividades, mira el avance y retoma '
                                  'las que quedaron a medias con un código.',
                              onTap: () => Navigator.pushNamed(
                                context,
                                AppRoutes.learning,
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          FadeSlideIn.staggered(
                            index: 2,
                            child: _TeacherAction(
                              icon: Icons.people_alt_outlined,
                              color: AppColors.primary,
                              title: 'Gestionar perfiles',
                              subtitle:
                                  'Crea o edita perfiles de niños y revisa '
                                  'sus resultados de cribado y práctica.',
                              onTap: () => Navigator.pushNamed(
                                context,
                                AppRoutes.childProfile,
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          FadeSlideIn.staggered(
                            index: 3,
                            child: AppCard(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(
                                    Icons.info_outline_rounded,
                                    color: AppColors.info,
                                    size: 22,
                                  ),
                                  const SizedBox(width: AppSpacing.md),
                                  Expanded(
                                    child: Text(
                                      'El resultado del cribado es orientativo '
                                      'y no constituye un diagnóstico. '
                                      'Acompaña a las familias a consultar a '
                                      'un profesional cuando sea necesario.',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: colors.textSecondary,
                                            height: 1.4,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: AppSpacing.md,
            child: FloatingHomeNav(
              selected: HomeSection.teacher,
              isTeacher: true,
              onSelected: (section) => openHomeSection(
                context,
                section,
                current: HomeSection.teacher,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TeacherAction extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _TeacherAction({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;

    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: AppRadius.mdAll,
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Icon(Icons.chevron_right_rounded, color: colors.textSecondary),
        ],
      ),
    );
  }
}
