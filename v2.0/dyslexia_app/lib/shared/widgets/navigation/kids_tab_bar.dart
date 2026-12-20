import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Entrada de una pestaña infantil: icono + etiqueta.
class KidsTabItem {
  final String label;
  final IconData icon;

  const KidsTabItem({required this.label, required this.icon});
}

/// Barra de pestañas con forma de píldora, pensada para niños.
///
/// Usa un indicador animado con gradiente de marca y fondo suave para que
/// las pestañas informativas sean claras, grandes y fáciles de tocar.
class KidsTabBar extends StatelessWidget {
  final TabController controller;
  final List<KidsTabItem> tabs;

  const KidsTabBar({super.key, required this.controller, required this.tabs});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.pillAll,
        border: Border.all(color: colors.border),
        boxShadow: AppShadows.low(AppColors.primary),
      ),
      child: TabBar(
        controller: controller,
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        splashBorderRadius: AppRadius.pillAll,
        labelColor: Colors.white,
        unselectedLabelColor: colors.textSecondary,
        labelStyle: theme.textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelStyle: theme.textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w600,
        ),
        indicator: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? const [Color(0xFF6C70FF), Color(0xFF00A38E)]
                : const [Color(0xFF6C70FF), Color(0xFF00BFA6)],
          ),
          borderRadius: AppRadius.pillAll,
          boxShadow: AppShadows.medium(AppColors.primary),
        ),
        tabs: [
          for (final tab in tabs)
            Tab(
              height: 42,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(tab.icon, size: 18),
                    const SizedBox(width: 6),
                    Text(tab.label, maxLines: 1),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
