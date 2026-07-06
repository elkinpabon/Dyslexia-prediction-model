import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Layout responsivo de las pantallas de autenticación (tablets landscape).
///
/// - Ancho >= [breakpoint]: branding a la izquierda y formulario a la
///   derecha, cada uno con su propio scroll para convivir con el teclado.
/// - Ancho menor: columna única con scroll.
class AuthLayout extends StatelessWidget {
  static const double breakpoint = 700;
  static const double _formMaxWidth = 480;

  final Widget branding;
  final Widget form;

  const AuthLayout({
    super.key,
    required this.branding,
    required this.form,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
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
                      constraints:
                          const BoxConstraints(maxWidth: _formMaxWidth),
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
              constraints: const BoxConstraints(maxWidth: _formMaxWidth),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  branding,
                  const SizedBox(height: AppSpacing.xxxl),
                  form,
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
