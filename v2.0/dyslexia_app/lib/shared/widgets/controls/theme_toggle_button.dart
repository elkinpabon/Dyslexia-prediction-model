import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_controller.dart';
import '../animations/tap_scale.dart';

/// Botón tipo interruptor para alternar entre tema claro y oscuro.
///
/// Muestra un sol o una luna que se desliza con una transición animada y
/// guarda la preferencia mediante [ThemeController].
class ThemeToggleButton extends StatelessWidget {
  final ThemeController? controller;

  const ThemeToggleButton({super.key, this.controller});

  @override
  Widget build(BuildContext context) {
    final themeController = controller ?? ThemeController.instance;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = context.colors;
    final tooltip = isDark ? 'Cambiar a tema claro' : 'Cambiar a tema oscuro';

    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: ListenableBuilder(
          listenable: themeController,
          builder: (context, _) {
            final currentDark = Theme.of(context).brightness == Brightness.dark;
            return TapScale(
              pressedScale: 0.94,
              onTap: () {
                HapticFeedback.selectionClick();
                themeController.toggle(Theme.of(context).brightness);
              },
              child: AnimatedContainer(
                duration: AppMotion.base,
                curve: AppMotion.standard,
                width: 68,
                height: 38,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: currentDark
                      ? colors.surfaceAlt
                      : AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: AppRadius.pillAll,
                  border: Border.all(
                    color: AppColors.primary.withValues(
                      alpha: currentDark ? 0.55 : 0.28,
                    ),
                    width: 1.4,
                  ),
                  boxShadow: AppShadows.low(AppColors.primary),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Iconos de fondo: sol a la izquierda, luna a la derecha.
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 5),
                        child: AnimatedOpacity(
                          duration: AppMotion.fast,
                          opacity: currentDark ? 0.55 : 0,
                          child: Icon(
                            Icons.wb_sunny_rounded,
                            size: 16,
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 5),
                        child: AnimatedOpacity(
                          duration: AppMotion.fast,
                          opacity: currentDark ? 0 : 0.55,
                          child: Icon(
                            Icons.nightlight_round,
                            size: 16,
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                    // Pulgar deslizante con el icono activo.
                    AnimatedAlign(
                      duration: AppMotion.base,
                      curve: AppMotion.playful,
                      alignment: currentDark
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: currentDark
                                ? const [Color(0xFF6C70FF), Color(0xFF4145C9)]
                                : const [Color(0xFFFFC857), Color(0xFFFF9A3D)],
                          ),
                          boxShadow: AppShadows.medium(
                            currentDark ? AppColors.primary : AppColors.warning,
                          ),
                        ),
                        child: AnimatedSwitcher(
                          duration: AppMotion.base,
                          transitionBuilder: (child, animation) {
                            return RotationTransition(
                              turns: Tween<double>(
                                begin: 0.75,
                                end: 1,
                              ).animate(animation),
                              child: FadeTransition(
                                opacity: animation,
                                child: child,
                              ),
                            );
                          },
                          child: Icon(
                            currentDark
                                ? Icons.nightlight_round
                                : Icons.wb_sunny_rounded,
                            key: ValueKey(currentDark),
                            size: 18,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
