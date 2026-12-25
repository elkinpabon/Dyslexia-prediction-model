import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/services/audio/audio_service.dart';
import '../../../shared/widgets/widgets.dart';
import 'activity_progress_scope.dart';

/// Explicación visible y hablada. La actividad espera la decisión del niño.
class GameInstructionsDialog extends StatefulWidget {
  final String title;
  final String instructions;
  final IconData icon;
  final Color accent;
  final AudioService audio;
  final bool isResuming;

  const GameInstructionsDialog({
    super.key,
    required this.title,
    required this.instructions,
    required this.icon,
    required this.accent,
    required this.audio,
    this.isResuming = false,
  });

  static Future<bool> show(
    BuildContext context, {
    required String title,
    required String instructions,
    required IconData icon,
    required Color accent,
    AudioService? audio,
  }) async {
    final voice = audio ?? AudioService();
    voice.prepare(instructions);
    // Las actividades llaman desde initState: esperar el primer frame.
    await WidgetsBinding.instance.endOfFrame;
    if (!context.mounted) return false;
    final progress = ActivityProgressScope.of(context);
    final start =
        await showAppDialog<bool>(
          context: context,
          dismissible: false,
          builder: (_) => GameInstructionsDialog(
            title: title,
            instructions: instructions,
            icon: icon,
            accent: accent,
            audio: voice,
            isResuming:
                progress != null &&
                (progress.isResuming || progress.rounds.isNotEmpty),
          ),
        ) ??
        false;
    if (start && context.mounted) progress?.onStart?.call();
    return start;
  }

  @override
  State<GameInstructionsDialog> createState() => _GameInstructionsDialogState();
}

class _GameInstructionsDialogState extends State<GameInstructionsDialog> {
  bool _starting = false;
  bool _reading = false;
  final _voiceOwner = Object();

  Future<void> _read() async {
    if (_reading) return;
    setState(() => _reading = true);
    try {
      await widget.audio.speak(widget.instructions, owner: _voiceOwner);
    } finally {
      if (mounted) setState(() => _reading = false);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _read();
    });
  }

  @override
  void dispose() {
    widget.audio.stopSpeaking(owner: _voiceOwner);
    super.dispose();
  }

  Future<void> _start() async {
    if (_starting) return;
    setState(() => _starting = true);
    await widget.audio.stopSpeaking(owner: _voiceOwner);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final compact = context.isCompactLandscape;
    final intro = widget.isResuming ? 'Retoma tu práctica' : 'Antes de jugar';
    final close = IconButton(
      tooltip: 'Volver al menú',
      onPressed: () => Navigator.pop(context, false),
      icon: const Icon(Icons.close_rounded),
    );
    return DialogFrame(
      maxWidth: 560,
      padding: AppSpacing.xxl,
      actions: LayoutBuilder(
        builder: (context, constraints) {
          final listen = AppButton.outline(
            label: 'Escuchar',
            icon: Icons.volume_up_rounded,
            color: widget.accent,
            expanded: true,
            isLoading: _reading,
            onPressed: _reading ? null : _read,
          );
          final start = AppButton(
            label: widget.isResuming ? 'Continuar' : 'A jugar',
            icon: Icons.play_arrow_rounded,
            color: widget.accent,
            expanded: true,
            onPressed: _starting ? null : _start,
          );
          if (constraints.maxWidth < 420) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                listen,
                const SizedBox(height: AppSpacing.md),
                start,
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: listen),
              const SizedBox(width: AppSpacing.md),
              Expanded(child: start),
            ],
          );
        },
      ),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (compact)
            // En celular todo el encabezado va en una fila: el alto es
            // para la explicación.
            Row(
              children: [
                // La mascota ocupa el lugar del icono: no quita alto.
                KidsMascot(
                  size: 48,
                  mood: MascotMood.think,
                  color: widget.accent,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        intro,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: widget.accent,
                        ),
                      ),
                      Text(
                        widget.title,
                        style: theme.textTheme.titleLarge,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                close,
              ],
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    intro,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: widget.accent,
                    ),
                  ),
                ),
                close,
              ],
            ),
            DialogHeading(
              icon: widget.icon,
              color: widget.accent,
              title: widget.title,
            ),
          ],
          SizedBox(height: compact ? AppSpacing.sm : AppSpacing.xl),
          if (compact)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: context.colors.surfaceAlt,
                borderRadius: AppRadius.mdAll,
              ),
              child: Text(
                widget.instructions,
                style: theme.textTheme.bodyLarge?.copyWith(height: 1.4),
                textAlign: TextAlign.center,
              ),
            )
          else
            // Con espacio, la mascota explica el juego en un globo.
            Row(
              children: [
                KidsMascot(
                  size: 96,
                  mood: MascotMood.think,
                  color: widget.accent,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: MascotBubble(
                    child: Text(
                      widget.instructions,
                      style: theme.textTheme.bodyLarge?.copyWith(height: 1.55),
                    ),
                  ),
                ),
              ],
            ),
          if (!compact) const SizedBox(height: AppSpacing.md),
        ],
      ),
    );
  }
}
