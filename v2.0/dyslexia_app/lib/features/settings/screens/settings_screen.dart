import 'package:flutter/material.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../../home/widgets/floating_home_nav.dart';
import '../../updates/services/apk_update_service.dart';
import '../../updates/widgets/apk_update_notice.dart';
import '../widgets/sound_volume_card.dart';

/// Configuración de la app: tema, sonido, actualizaciones, cuenta e
/// información.
class SettingsScreen extends StatelessWidget {
  final bool? isTeacher;
  final ApkUpdateService? updateService;

  const SettingsScreen({super.key, this.isTeacher, this.updateService});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final teacher = isTeacher ?? currentUserIsTeacher();

    return AppScaffold(
      body: Stack(
        children: [
          Column(
            children: [
              const ScreenHeader(
                title: 'Configuración',
                subtitle: 'Apariencia, sonido, actualizaciones y cuenta',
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
                          ApkUpdateNotice(
                            showCheckButton: true,
                            service: updateService,
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          FadeSlideIn(
                            child: AppCard(
                              child: Row(
                                children: [
                                  _LeadingIcon(
                                    icon: Icons.palette_outlined,
                                    color: AppColors.primary,
                                  ),
                                  const SizedBox(width: AppSpacing.md),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Tema de la app',
                                          style: theme.textTheme.titleMedium,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Cambia entre modo claro y oscuro. '
                                          'Se recuerda en este dispositivo.',
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                color: colors.textSecondary,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  const ThemeToggleButton(),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          FadeSlideIn.staggered(
                            index: 1,
                            child: const SoundVolumeCard(),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          FadeSlideIn.staggered(
                            index: 2,
                            child: AppCard(
                              padding: EdgeInsets.zero,
                              child: ListTile(
                                shape: RoundedRectangleBorder(
                                  borderRadius: AppRadius.lgAll,
                                ),
                                leading: const _LeadingIcon(
                                  icon: Icons.account_circle_outlined,
                                  color: AppColors.secondary,
                                ),
                                title: const Text('Mi perfil'),
                                subtitle: const Text('Edita tu nombre y edad'),
                                trailing: const Icon(
                                  Icons.chevron_right_rounded,
                                ),
                                onTap: () => Navigator.pushNamed(
                                  context,
                                  AppRoutes.parentProfile,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          FadeSlideIn.staggered(
                            index: 3,
                            child: AppCard(
                              padding: EdgeInsets.zero,
                              child: ListTile(
                                shape: RoundedRectangleBorder(
                                  borderRadius: AppRadius.lgAll,
                                ),
                                leading: const _LeadingIcon(
                                  icon: Icons.info_outline_rounded,
                                  color: AppColors.info,
                                ),
                                title: const Text('Acerca de DyslexiaApp'),
                                subtitle: const Text(
                                  'Versión, aviso clínico y privacidad',
                                ),
                                trailing: const Icon(
                                  Icons.chevron_right_rounded,
                                ),
                                onTap: () => Navigator.pushNamed(
                                  context,
                                  AppRoutes.about,
                                ),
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
              selected: HomeSection.settings,
              isTeacher: teacher,
              onSelected: (section) => openHomeSection(
                context,
                section,
                current: HomeSection.settings,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LeadingIcon extends StatelessWidget {
  final IconData icon;
  final Color color;

  const _LeadingIcon({required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: AppRadius.mdAll,
      ),
      child: Icon(icon, color: color, size: 22),
    );
  }
}
