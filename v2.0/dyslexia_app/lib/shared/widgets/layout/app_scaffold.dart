import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Scaffold base de la app: fondo con gradiente sutil de marca + SafeArea.
///
/// El gradiente usa colores del tema, así que funciona en claro y oscuro.
class AppScaffold extends StatelessWidget {
  final Widget body;
  final PreferredSizeWidget? appBar;
  final Widget? floatingActionButton;
  final bool useGradient;
  final Color? accent;

  /// Decoración detrás del contenido; llega hasta los bordes de la pantalla.
  final Widget? background;

  const AppScaffold({
    super.key,
    required this.body,
    this.appBar,
    this.floatingActionButton,
    this.useGradient = true,
    this.accent,
    this.background,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final tint = accent ?? AppColors.primary;
    return Scaffold(
      appBar: appBar,
      extendBodyBehindAppBar: false,
      floatingActionButton: floatingActionButton,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: useGradient
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color.alphaBlend(
                      tint.withValues(alpha: 0.06),
                      colors.background,
                    ),
                    colors.background,
                  ],
                )
              : null,
          color: useGradient ? null : colors.background,
        ),
        child: background == null
            ? SafeArea(child: body)
            : Stack(
                children: [
                  Positioned.fill(child: background!),
                  SafeArea(child: body),
                ],
              ),
      ),
    );
  }
}
