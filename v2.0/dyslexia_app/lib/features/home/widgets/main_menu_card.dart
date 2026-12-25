import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/feedback/teacher_help_button.dart';

/// Tarjeta de acceso del menú principal: fondo de color propio, icono
/// grande y un dibujo de fondo que identifica la actividad de un vistazo.
class MainMenuCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String description;

  /// Icono del distintivo junto al título.
  final IconData icon;

  /// Dibujo grande y tenue del fondo.
  final IconData decorIcon;
  final Gradient gradient;
  final String actionLabel;
  final TeacherHelp helpTopic;
  final VoidCallback onTap;

  const MainMenuCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.description,
    required this.icon,
    required this.decorIcon,
    required this.gradient,
    required this.onTap,
    required this.helpTopic,
    required this.actionLabel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final deep = gradient.colors.last;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: AppRadius.lgAll,
        boxShadow: AppShadows.medium(deep),
      ),
      child: Stack(
        children: [
          // Adornos: no reciben toques ni se anuncian al lector de pantalla.
          Positioned(
            right: -34,
            top: -46,
            child: _Bubble(size: 150, alpha: 0.10),
          ),
          Positioned(
            right: -16,
            bottom: -26,
            child: ExcludeSemantics(
              child: Icon(
                decorIcon,
                size: 148,
                color: Colors.white.withValues(alpha: 0.16),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(icon, color: deep, size: 30),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                subtitle,
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      description,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                ),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: deep,
                      ),
                      onPressed: onTap,
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: Text(actionLabel),
                    ),
                    TeacherHelpButton(
                      topic: helpTopic,
                      showLabel: true,
                      color: Colors.white,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final double size;
  final double alpha;

  const _Bubble({required this.size, required this.alpha});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: alpha),
        shape: BoxShape.circle,
      ),
    );
  }
}
