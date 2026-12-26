import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../controllers/screening_test_controller.dart';
import 'phase_layout.dart';

/// Lumi guiando la tarea: dice en su globo, y en voz alta, qué hay que hacer.
/// Al tocarla lo explica con más detalle.
class InstructionPanel extends StatelessWidget {
  final ScreeningTestController controller;

  /// Lo que hay que mirar para responder (p. ej. la letra que se busca).
  final Widget? model;

  /// Botón para volver a escuchar el estímulo.
  final Widget? action;

  const InstructionPanel({
    super.key,
    required this.controller,
    this.model,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final compact = PhaseLayout.isCompact(context);
    final textTheme = Theme.of(context).textTheme;
    final text = Text(
      controller.lumiText,
      style: (compact ? textTheme.titleMedium : textTheme.headlineSmall)
          ?.copyWith(fontWeight: FontWeight.w600, height: 1.35),
    );
    final gap = SizedBox(height: compact ? AppSpacing.sm : AppSpacing.md);
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? AppSpacing.xs : AppSpacing.xxl,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          TalkingLumi(
            size: compact ? 76 : 148,
            color: AppColors.primary,
            onTap: controller.speakHelp,
          ),
          SizedBox(width: compact ? 0 : AppSpacing.sm),
          Flexible(
            child: MascotBubble(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? AppSpacing.md : AppSpacing.xxl,
                vertical: compact ? AppSpacing.sm : AppSpacing.lg,
              ),
              child: compact || model == null
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        text,
                        if (model != null) ...[gap, Center(child: model)],
                        if (action != null) ...[gap, action!],
                      ],
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(child: text),
                        const SizedBox(width: AppSpacing.xxl),
                        model!,
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Altavoz: repite la letra o la palabra que dijo Lumi.
class ReplayButton extends StatelessWidget {
  final bool playing;
  final VoidCallback onPressed;

  const ReplayButton({
    super.key,
    required this.playing,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) => AppButton(
    label: playing ? 'Escucha…' : 'Oír otra vez',
    icon: Icons.volume_up_rounded,
    onPressed: playing ? null : onPressed,
  );
}

/// Pide a Lumi que explique la tarea con más detalle.
class PhaseHelpButton extends StatelessWidget {
  final ScreeningTestController controller;

  const PhaseHelpButton({super.key, required this.controller});

  @override
  Widget build(BuildContext context) => AppButton.ghost(
    label: 'Ayúdame, Lumi',
    icon: Icons.help_outline_rounded,
    color: context.colors.textPrimary,
    onPressed: controller.speakHelp,
  );
}
