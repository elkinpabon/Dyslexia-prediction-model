import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/router/app_router.dart';
import '../../../data/models/child_profile.dart';
import '../../../shared/widgets/widgets.dart';
import '../../../shared/widgets/feedback/teacher_help_button.dart';

/// Cabecera compacta del Home: perfil del niño seleccionado y controles
/// de tema, ayuda, conexión y cuenta. La navegación principal vive en el
/// menú flotante inferior.
class HomeHeader extends StatelessWidget {
  final ChildProfile? selectedChild;
  final bool hasChildren;
  final VoidCallback onSelectChild;
  final VoidCallback? onLogout;
  final Widget connectionStatus;

  const HomeHeader({
    super.key,
    required this.selectedChild,
    required this.hasChildren,
    required this.onSelectChild,
    this.onLogout,
    required this.connectionStatus,
  });

  @override
  Widget build(BuildContext context) {
    final controls = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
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
    final childChip = _ChildChip(
      selectedChild: selectedChild,
      hasChildren: hasChildren,
      onTap: onSelectChild,
    );

    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth >= 460
          ? Row(
              children: [
                Flexible(child: childChip),
                const SizedBox(width: AppSpacing.sm),
                controls,
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                childChip,
                const SizedBox(height: AppSpacing.sm),
                Align(
                  alignment: Alignment.centerRight,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: controls,
                  ),
                ),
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
            Flexible(
              child: ConstrainedBox(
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
