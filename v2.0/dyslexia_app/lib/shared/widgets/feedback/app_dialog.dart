import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../buttons/app_button.dart';

/// Marco común de los diálogos: el cuerpo se desplaza si no cabe y las
/// acciones quedan siempre a la vista.
///
/// En un celular horizontal hay muy poco alto: con las acciones dentro del
/// desplazamiento, el botón para continuar quedaba cortado.
class DialogFrame extends StatelessWidget {
  final Widget body;
  final Widget? actions;
  final double maxWidth;
  final double padding;

  const DialogFrame({
    super.key,
    required this.body,
    this.actions,
    this.maxWidth = 440,
    this.padding = AppSpacing.xxxl,
  });

  /// Lado de la burbuja del icono según el alto disponible.
  static double iconSize(BuildContext context) =>
      context.isCompactLandscape ? 48 : 72;

  @override
  Widget build(BuildContext context) {
    final compact = context.isCompactLandscape;
    final pad = compact ? AppSpacing.lg : padding;
    return Dialog(
      insetPadding: compact
          ? const EdgeInsets.symmetric(horizontal: 24, vertical: 12)
          : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      child: ConstrainedBox(
        // Más ancho en celular: el texto ocupa menos líneas.
        constraints: BoxConstraints(
          maxWidth: compact && maxWidth < 600 ? 600 : maxWidth,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  pad,
                  pad,
                  pad,
                  actions == null ? pad : AppSpacing.md,
                ),
                child: body,
              ),
            ),
            if (actions != null)
              Padding(
                padding: EdgeInsets.fromLTRB(pad, 0, pad, pad),
                child: actions,
              ),
          ],
        ),
      ),
    );
  }
}

/// Burbuja de color con el icono del diálogo y su título: en columna, o en
/// fila cuando el alto es escaso.
class DialogHeading extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;

  const DialogHeading({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    final compact = context.isCompactLandscape;
    final size = DialogFrame.iconSize(context);
    final bubble = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: size * 0.53, color: color),
    );
    final text = Text(
      title,
      style: Theme.of(context).textTheme.headlineSmall,
      textAlign: TextAlign.center,
    );
    if (compact) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          bubble,
          const SizedBox(width: AppSpacing.md),
          Flexible(child: text),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        bubble,
        const SizedBox(height: AppSpacing.xl),
        text,
      ],
    );
  }
}

/// Diálogo estándar: icono en burbuja de color, título, mensaje y acciones.
class AppDialog extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String? message;
  final Widget? content;
  final List<Widget> actions;

  const AppDialog({
    super.key,
    required this.icon,
    required this.title,
    this.iconColor = AppColors.primary,
    this.message,
    this.content,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final compact = context.isCompactLandscape;
    return DialogFrame(
      body: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DialogHeading(icon: icon, color: iconColor, title: title),
          if (message != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              message!,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: context.colors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
          ],
          if (content != null) ...[
            SizedBox(height: compact ? AppSpacing.md : AppSpacing.xl),
            content!,
          ],
          if (actions.isNotEmpty && !compact)
            const SizedBox(height: AppSpacing.md),
        ],
      ),
      actions: actions.isEmpty
          ? null
          : OverflowBar(
              alignment: MainAxisAlignment.center,
              overflowAlignment: OverflowBarAlignment.center,
              spacing: AppSpacing.md,
              overflowSpacing: AppSpacing.sm,
              children: actions,
            ),
    );
  }
}

/// Muestra un diálogo con la transición estándar (fade + zoom sutil sobre
/// fondo desenfocado). Toda la app debe abrir diálogos con esta función.
Future<T?> showAppDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool dismissible = true,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: dismissible,
    barrierLabel: 'dialog',
    barrierColor: Colors.black.withValues(alpha: 0.45),
    transitionDuration: AppMotion.base,
    pageBuilder: (context, _, __) => SafeArea(child: builder(context)),
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: AppMotion.playful,
      );
      return BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: 3 * animation.value,
          sigmaY: 3 * animation.value,
        ),
        child: FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.92, end: 1).animate(curved),
            child: child,
          ),
        ),
      );
    },
  );
}

/// Confirmación rápida (dos botones). Devuelve true si el usuario confirma.
Future<bool> showAppConfirmDialog(
  BuildContext context, {
  required String title,
  String? message,
  String confirmLabel = 'Aceptar',
  String cancelLabel = 'Cancelar',
  IconData icon = Icons.help_outline_rounded,
  Color iconColor = AppColors.primary,
  bool destructive = false,
}) async {
  final result = await showAppDialog<bool>(
    context: context,
    builder: (context) => AppDialog(
      icon: icon,
      iconColor: destructive ? AppColors.error : iconColor,
      title: title,
      message: message,
      actions: [
        AppButton.outline(
          label: cancelLabel,
          onPressed: () => Navigator.pop(context, false),
        ),
        AppButton(
          label: confirmLabel,
          variant: destructive
              ? AppButtonVariant.danger
              : AppButtonVariant.primary,
          onPressed: () => Navigator.pop(context, true),
        ),
      ],
    ),
  );
  return result ?? false;
}
