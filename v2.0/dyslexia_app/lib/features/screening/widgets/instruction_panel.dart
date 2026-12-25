import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';
import 'phase_layout.dart';

/// Banner de instrucción de la tarea actual: icono de la fase, texto grande
/// legible para niños y una acción opcional (p. ej. botón de audio).
class InstructionPanel extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String text;
  final Widget? action;

  const InstructionPanel({
    super.key,
    required this.icon,
    required this.accent,
    required this.text,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    // En celular la consigna ocupa media pantalla: menos margen y letra.
    final compact = PhaseLayout.isCompact(context);
    final textTheme = Theme.of(context).textTheme;
    return Container(
      margin: EdgeInsets.symmetric(
        horizontal: compact ? AppSpacing.sm : AppSpacing.xxl,
      ),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? AppSpacing.md : AppSpacing.xl,
        vertical: compact ? AppSpacing.md : AppSpacing.lg,
      ),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.1),
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: accent.withValues(alpha: 0.35), width: 1.6),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: accent, size: 26),
              const SizedBox(width: AppSpacing.md),
              Flexible(
                child: Text(
                  text,
                  style:
                      (compact ? textTheme.titleMedium : textTheme.titleLarge)
                          ?.copyWith(
                            color: accent,
                            fontWeight: FontWeight.w700,
                          ),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
          if (action != null) ...[
            SizedBox(height: compact ? AppSpacing.md : AppSpacing.lg),
            action!,
          ],
        ],
      ),
    );
  }
}

/// Botón de ayuda contextual: lee la ayuda con TTS y la muestra en pantalla.
class PhaseHelpButton extends StatelessWidget {
  final String helpText;
  final Color accent;
  final Future<void> Function(String text) onSpeak;

  const PhaseHelpButton({
    super.key,
    required this.helpText,
    required this.accent,
    required this.onSpeak,
  });

  @override
  Widget build(BuildContext context) {
    return AppButton.ghost(
      label: 'Ayuda',
      icon: Icons.help_outline_rounded,
      color: accent,
      onPressed: () async {
        await onSpeak(helpText);
        if (!context.mounted) return;
        AppSnackbar.info(context, helpText);
      },
    );
  }
}
