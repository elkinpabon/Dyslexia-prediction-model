import 'package:flutter/material.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/services/db/storage_service.dart';

/// Secciones principales accesibles desde el menú flotante inferior.
enum HomeSection { home, profiles, teacher, settings }

/// Menú flotante inferior con las secciones principales de la app.
///
/// Se muestra sobre el contenido, centrado y con forma de píldora. La opción
/// «Perfil docente» solo aparece cuando la cuenta tiene rol de profesor.
class FloatingHomeNav extends StatelessWidget {
  final HomeSection selected;
  final bool isTeacher;
  final ValueChanged<HomeSection> onSelected;

  const FloatingHomeNav({
    super.key,
    required this.selected,
    required this.isTeacher,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final items = <(HomeSection, String, IconData)>[
      (HomeSection.home, 'Inicio', Icons.home_rounded),
      (HomeSection.profiles, 'Perfiles', Icons.people_alt_rounded),
      if (isTeacher)
        (HomeSection.teacher, 'Perfil docente', Icons.school_rounded),
      (HomeSection.settings, 'Configuración', Icons.settings_rounded),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: AppRadius.pillAll,
              border: Border.all(color: colors.border),
              boxShadow: AppShadows.medium(Colors.black),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final item in items)
                    _NavItem(
                      label: item.$2,
                      icon: item.$3,
                      selected: selected == item.$1,
                      onTap: () => onSelected(item.$1),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: AppRadius.pillAll,
          onTap: onTap,
          child: AnimatedContainer(
            duration: AppMotion.base,
            curve: AppMotion.emphasized,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm + 2,
            ),
            decoration: BoxDecoration(
              gradient: selected ? AppColors.primaryGradient : null,
              borderRadius: AppRadius.pillAll,
              boxShadow: selected
                  ? AppShadows.medium(AppColors.primary)
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: selected ? Colors.white : colors.textSecondary,
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: selected ? Colors.white : colors.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String? _currentUserId() {
  try {
    return StorageService().getUserProfile()?.id;
  } catch (_) {
    return null;
  }
}

/// Indica si la cuenta guardada en el dispositivo es docente.
bool currentUserIsTeacher() {
  try {
    return StorageService().getUserProfile()?.isTeacher ?? false;
  } catch (_) {
    return false;
  }
}

/// Navega entre las secciones del menú flotante.
///
/// Desde Inicio se apila la sección para poder volver; entre pantallas
/// secundarias se reemplaza la ruta para que «Atrás» regrese al Inicio.
Future<void> openHomeSection(
  BuildContext context,
  HomeSection target, {
  required HomeSection current,
}) async {
  if (target == current) return;
  final navigator = Navigator.of(context);
  if (target == HomeSection.home) {
    navigator.popUntil((route) => route.isFirst);
    return;
  }
  final route = switch (target) {
    HomeSection.profiles => AppRoutes.childProfile,
    HomeSection.teacher => AppRoutes.teacherProfile,
    HomeSection.settings => AppRoutes.settings,
    HomeSection.home => AppRoutes.home,
  };
  final arguments = target == HomeSection.profiles ? _currentUserId() : null;
  if (current == HomeSection.home) {
    await navigator.pushNamed(route, arguments: arguments);
  } else {
    await navigator.pushReplacementNamed(route, arguments: arguments);
  }
}
