import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/services/audio/sound_effects.dart';
import '../../../data/services/audio/sound_settings.dart';
import '../../../shared/widgets/widgets.dart';

/// Selector de volumen de los efectos de sonido: sube, baja o silencia.
///
/// Al soltar el selector suena un toque de muestra con el volumen elegido.
class SoundVolumeCard extends StatelessWidget {
  final SoundSettings? settings;

  const SoundVolumeCard({super.key, this.settings});

  static const Color _accent = AppColors.sunny;
  static const Color _icon = AppColors.warning;

  @override
  Widget build(BuildContext context) {
    final sound = settings ?? SoundSettings.instance;
    final theme = Theme.of(context);
    final colors = context.colors;

    return ListenableBuilder(
      listenable: sound,
      builder: (context, _) {
        final muted = sound.isMuted;
        return AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: _accent.withValues(alpha: 0.18),
                      borderRadius: AppRadius.mdAll,
                    ),
                    child: Icon(
                      muted
                          ? Icons.volume_off_rounded
                          : (sound.volume < 0.5
                                ? Icons.volume_down_rounded
                                : Icons.volume_up_rounded),
                      color: _icon,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Volumen de los sonidos',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Toques, aciertos y premios. La voz de las '
                          'instrucciones no se silencia: usa el volumen del '
                          'dispositivo.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  IconButton(
                    tooltip: muted ? 'Activar sonidos' : 'Silenciar sonidos',
                    onPressed: () async {
                      await sound.toggleMute();
                      SoundEffects.play(Sfx.tap);
                    },
                    icon: Icon(
                      muted
                          ? Icons.volume_off_rounded
                          : Icons.volume_mute_rounded,
                    ),
                  ),
                  Expanded(
                    child: Slider(
                      value: sound.volume,
                      divisions: SoundSettings.steps,
                      label: muted ? 'Silencio' : '${sound.percent} %',
                      semanticFormatterCallback: (value) => value <= 0
                          ? 'Silencio'
                          : '${(value * 100).round()} por ciento',
                      onChanged: sound.preview,
                      onChangeEnd: (value) async {
                        await sound.setVolume(value);
                        SoundEffects.play(Sfx.tap);
                      },
                    ),
                  ),
                  SizedBox(
                    width: 76,
                    child: Text(
                      muted ? 'Silencio' : '${sound.percent} %',
                      textAlign: TextAlign.end,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: muted
                            ? colors.textSecondary
                            : colors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
