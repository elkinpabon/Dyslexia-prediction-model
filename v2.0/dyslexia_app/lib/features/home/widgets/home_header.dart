import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/router/app_router.dart';
import '../../../data/models/child_profile.dart';
import '../../../shared/widgets/widgets.dart';
import '../../../shared/widgets/feedback/teacher_help_button.dart';

/// Cabecera del Home: branding de la app + selector de niño + acceso a
/// perfiles, en una sola barra superior pensada para landscape.
class HomeHeader extends StatelessWidget {
  final ChildProfile? selectedChild;
  final bool hasChildren;
  final VoidCallback onSelectChild;
  final VoidCallback onOpenProfiles;
  final VoidCallback? onLogout;
  final Widget connectionStatus;

  const HomeHeader({
    super.key,
    required this.selectedChild,
    required this.hasChildren,
    required this.onSelectChild,
    required this.onOpenProfiles,
    this.onLogout,
    required this.connectionStatus,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;

    final branding = Row(
      children: [
        // Branding
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            gradient: AppColors.primaryGradient,
            borderRadius: AppRadius.lgAll,
            boxShadow: AppShadows.medium(AppColors.primary),
          ),
          child: const Icon(
            Icons.auto_stories_rounded,
            color: Colors.white,
            size: 30,
          ),
        ),
        const SizedBox(width: AppSpacing.lg),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'DyslexiaApp',
                style: theme.textTheme.headlineSmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                'Aprende jugando, paso a paso',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.textSecondary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
    final controls = Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _ChildChip(
          selectedChild: selectedChild,
          hasChildren: hasChildren,
          onTap: onSelectChild,
        ),
        _ProfilesButton(onTap: onOpenProfiles),
        const ThemeToggleButton(),
        const TeacherHelpButton(topic: TeacherHelp.menu),
        connectionStatus,
        PopupMenuButton<String>(
          tooltip: 'Opciones de cuenta',
          icon: const Icon(Icons.account_circle_outlined),
          onSelected: (value) {
            if (value == 'profile') {
              Navigator.pushNamed(context, AppRoutes.parentProfile);
            } else {
              onLogout?.call();
            }
          },
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'profile', child: Text('Mi perfil')),
            PopupMenuItem(
              value: 'logout',
              enabled: onLogout != null,
              child: const Text('Cerrar sesión'),
            ),
          ],
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth >= 820
          ? Row(
              children: [
                Expanded(child: branding),
                const SizedBox(width: AppSpacing.lg),
                Flexible(flex: 2, child: controls),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                branding,
                const SizedBox(height: AppSpacing.md),
                controls,
              ],
            ),
    );
  }
}

/// Chip elegante con el niño seleccionado (avatar por inicial + nombre).
class _ChildChip extends StatelessWidget {
  final ChildProfile? selectedChild;
  final bool hasChildren;
  final VoidCallback onTap;

  const _ChildChip({
    required this.selectedChild,
    required this.hasChildren,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final child = selectedChild;
    final accent = child != null ? AppColors.secondary : AppColors.warning;

    return TapScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: AppRadius.pillAll,
          border: Border.all(color: accent.withValues(alpha: 0.4), width: 1.4),
          boxShadow: AppShadows.low(accent),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: child != null
                  ? Text(
                      child.name.isNotEmpty ? child.name[0].toUpperCase() : '?',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w700,
                      ),
                    )
                  : Icon(Icons.face_rounded, color: accent, size: 20),
            ),
            const SizedBox(width: AppSpacing.sm),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 140),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    child?.name ?? 'Sin perfil',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    child != null ? '${child.age} años' : 'Crea uno para jugar',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Icon(
              hasChildren ? Icons.expand_more_rounded : Icons.add_rounded,
              color: colors.textSecondary,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

/// Acceso a la gestión de perfiles de niños.
class _ProfilesButton extends StatelessWidget {
  final VoidCallback onTap;

  const _ProfilesButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;

    return TapScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: AppRadius.pillAll,
          border: Border.all(color: colors.border),
          boxShadow: AppShadows.low(Colors.black),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.people_alt_rounded,
              color: AppColors.primary,
              size: 20,
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              'Perfiles',
              style: theme.textTheme.labelLarge?.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
