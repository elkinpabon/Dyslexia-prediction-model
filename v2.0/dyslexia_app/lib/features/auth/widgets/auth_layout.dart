import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/backgrounds/wave_background.dart';
import '../../../shared/widgets/controls/theme_toggle_button.dart';

/// Layout responsivo de las pantallas de autenticación (landscape).
///
/// - Fondo de ondas suaves, el mismo del menú principal.
/// - Botón de tema claro/oscuro flotando en la esquina superior izquierda,
///   sin quitarle alto al formulario.
/// - Ancho >= [breakpoint]: branding a la izquierda y formulario a la
///   derecha, cada uno con su propio scroll para convivir con el teclado.
/// - Ancho menor: columna única con scroll.
class AuthLayout extends StatelessWidget {
  static const double breakpoint = 700;
  static const double _formMaxWidth = 480;

  final Widget branding;
  final Widget form;
  final bool showBackground;

  const AuthLayout({
    super.key,
    required this.branding,
    required this.form,
    this.showBackground = true,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        if (showBackground) const Positioned.fill(child: WaveBackground()),
        Column(
          children: [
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
                                vertical: AppSpacing.lg,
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
                            // Deja libre la esquina del botón de tema.
                            const SizedBox(height: AppSpacing.xxl),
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
        const Positioned(
          left: AppSpacing.lg,
          top: AppSpacing.md,
          child: ThemeToggleButton(),
        ),
      ],
    );
  }
}
