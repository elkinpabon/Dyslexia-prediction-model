import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Distribución común de una tarea del cribado: qué se pide ([prompt]),
/// dónde se responde ([answers]) y la ayuda.
///
/// En tablet va todo en columna. En un celular horizontal no cabría: la
/// consigna pasa a la izquierda y las respuestas a la derecha, para que el
/// niño vea todas las opciones sin deslizar.
class PhaseLayout extends StatelessWidget {
  final Widget prompt;
  final Widget answers;
  final Widget? help;

  /// Separación entre consigna y respuestas en la distribución en columna.
  final double gap;

  const PhaseLayout({
    super.key,
    required this.prompt,
    required this.answers,
    this.help,
    this.gap = AppSpacing.xxl,
  });

  /// Pantalla baja y ancha: un celular en horizontal.
  static bool isCompact(BuildContext context) => context.isCompactLandscape;

  @override
  Widget build(BuildContext context) {
    if (!isCompact(context)) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          prompt,
          SizedBox(height: gap),
          answers,
          if (help != null) ...[const SizedBox(height: AppSpacing.xxl), help!],
        ],
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                prompt,
                if (help != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  help!,
                ],
              ],
            ),
          ),
          Expanded(flex: 6, child: Center(child: answers)),
        ],
      ),
    );
  }
}
