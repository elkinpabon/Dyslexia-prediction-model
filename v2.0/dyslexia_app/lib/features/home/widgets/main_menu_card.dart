import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/feedback/teacher_help_button.dart';
import '../../../shared/widgets/widgets.dart';

/// Tarjeta de acceso del menú principal: color propio, Lumi y un botón grande
/// que ocupa todo el ancho.
class MainMenuCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String description;

  /// Icono del distintivo junto al título.
  final IconData icon;

  /// Ánimo de Lumi en la tarjeta.
  final MascotMood mood;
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
    this.mood = MascotMood.happy,
    required this.gradient,
    required this.onTap,
    required this.helpTopic,
    required this.actionLabel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final deep = gradient.colors.last;
    // En un celular horizontal la tarjeta se compacta: el botón debe verse
    // sin deslizar.
    final compact = context.isCompactLandscape;
    final wide = !compact && MediaQuery.sizeOf(context).width >= 760;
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
          Padding(
            padding: compact
                ? const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.lg,
                    0,
                  )
                : const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (!compact) ...[
                                Icon(icon, color: Colors.white, size: 30),
                                const SizedBox(height: AppSpacing.xs),
                              ],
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
                        const SizedBox(width: AppSpacing.sm),
                        Container(
                          padding: EdgeInsets.all(wide ? 10 : 6),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.92),
                            shape: BoxShape.circle,
                          ),
                          child: KidsMascot(size: wide ? 104 : 52, mood: mood),
                        ),
                      ],
                    ),
                    if (!compact) ...[
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        description,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PlayButton(
                      label: actionLabel,
                      foreground: deep,
                      height: compact ? 60 : 68,
                      onPressed: onTap,
                    ),
                    if (!compact) const SizedBox(height: AppSpacing.xs),
                    Center(
                      child: TeacherHelpButton(
                        topic: helpTopic,
                        showLabel: true,
                        color: Colors.white,
                      ),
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
