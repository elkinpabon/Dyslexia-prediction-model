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

  const AppScaffold({
    super.key,
    required this.body,
    this.appBar,
    this.floatingActionButton,
    this.useGradient = true,
    this.accent,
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
        child: SafeArea(child: body),
      ),
    );
  }
}
