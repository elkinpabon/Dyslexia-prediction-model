import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/router/app_router.dart';
import '../../../data/models/child_profile.dart';
import '../../../shared/widgets/widgets.dart';
import '../../../shared/widgets/feedback/teacher_help_button.dart';
import 'connection_status_button.dart';

/// Cabecera compacta del Home: perfil del niño seleccionado y controles
/// de tema, ayuda, conexión y cuenta. La navegación principal vive en el
/// menú flotante inferior.
class HomeHeader extends StatelessWidget {
  final ChildProfile? selectedChild;
  final bool hasChildren;
  final VoidCallback onSelectChild;
  final VoidCallback? onLogout;
  final bool isCheckingConnection;
  final bool isConnected;
  final VoidCallback onRetryConnection;

  const HomeHeader({
    super.key,
    required this.selectedChild,
    required this.hasChildren,
    required this.onSelectChild,
    this.onLogout,
    required this.isCheckingConnection,
    required this.isConnected,
    required this.onRetryConnection,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final utilityActions = DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border),
        borderRadius: AppRadius.pillAll,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const ThemeToggleButton(),
            const TeacherHelpButton(topic: TeacherHelp.menu),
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
        ),
      ),
    );
    final childChip = _ChildChip(
      selectedChild: selectedChild,
      hasChildren: hasChildren,
      onTap: onSelectChild,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final controls = Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            ConnectionStatusButton(
              isChecking: isCheckingConnection,
              isConnected: isConnected,
              onRetry: onRetryConnection,
              showLabel:
                  constraints.maxWidth >= 700 &&
                  MediaQuery.textScalerOf(context).scale(14) <= 21,
            ),
            utilityActions,
          ],
        );

        if (constraints.maxWidth >= 500) {
          return Row(
            children: [
              Expanded(
                child: Align(alignment: Alignment.centerLeft, child: childChip),
              ),
              const SizedBox(width: AppSpacing.md),
              Flexible(
                child: Align(alignment: Alignment.centerRight, child: controls),
              ),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.sm,
          children: [
            childChip,
            Align(alignment: Alignment.centerRight, child: controls),
          ],
        );
      },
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

    return Semantics(
      button: true,
      child: TapScale(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: AppRadius.pillAll,
            border: Border.all(
              color: accent.withValues(alpha: 0.4),
              width: 1.4,
            ),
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
                        child.name.isNotEmpty
                            ? child.name[0].toUpperCase()
                            : '?',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: accent,
                          fontWeight: FontWeight.w700,
                        ),
                      )
                    : Icon(Icons.face_rounded, color: accent, size: 20),
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      child?.name ??
                          (hasChildren ? 'Elegir perfil' : 'Crear perfil'),
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      child != null
                          ? '${child.age} años · Cambiar perfil'
                          : hasChildren
                          ? 'Selecciona quién hará la actividad'
                          : 'Añade un perfil para empezar',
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
      ),
    );
  }
}
