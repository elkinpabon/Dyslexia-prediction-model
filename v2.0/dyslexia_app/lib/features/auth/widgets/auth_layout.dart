import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/backgrounds/kids_background.dart';
import '../../../shared/widgets/controls/theme_toggle_button.dart';

/// Layout responsivo de las pantallas de autenticación (landscape).
///
/// - Fondo infantil con siluetas de niños y juguetes.
/// - Botón de tema claro/oscuro en la esquina superior derecha.
/// - Ancho >= [breakpoint]: branding a la izquierda y formulario a la
///   derecha, cada uno con su propio scroll para convivir con el teclado.
/// - Ancho menor: columna única con scroll.
class AuthLayout extends StatelessWidget {
  static const double breakpoint = 700;
  static const double _formMaxWidth = 480;

  final Widget branding;
  final Widget form;
  final bool showKidsBackground;

  const AuthLayout({
    super.key,
    required this.branding,
    required this.form,
    this.showKidsBackground = true,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        if (showKidsBackground) const Positioned.fill(child: KidsBackground()),
        Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xxl,
                AppSpacing.md,
                AppSpacing.xl,
                0,
              ),
              child: const Align(
                alignment: Alignment.centerRight,
                child: ThemeToggleButton(),
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth >= breakpoint) {
                    return Row(
                      children: [
                        Expanded(
                          flex: 5,
                          child: Center(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.all(AppSpacing.xxxl),
                              child: branding,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 6,
                          child: Center(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.xxxl,
                                vertical: AppSpacing.xxl,
                              ),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: _formMaxWidth,
                                ),
                                child: form,
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  }

                  return Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(AppSpacing.xxl),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: _formMaxWidth,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            branding,
                            const SizedBox(height: AppSpacing.xxl),
                            form,
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ],
    );
  }
}
