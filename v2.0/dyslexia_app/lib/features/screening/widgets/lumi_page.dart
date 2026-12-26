import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/services/audio/audio_service.dart';
import '../../../shared/widgets/widgets.dart';
import 'phase_scene.dart';

/// Página en la que Lumi le habla al niño: bienvenida y explicación de cada
/// parada. Lee [speech] al abrirse y otra vez cuando se la toca.
class LumiPage extends StatefulWidget {
  final Color accent;
  final Widget top;
  final String title;
  final String speech;

  /// Línea pequeña sobre el título.
  final String? overline;
  final IconData? icon;

  /// Contenido bajo el globo.
  final Widget? extra;
  final String actionLabel;
  final VoidCallback onAction;
  final AudioService? audio;

  const LumiPage({
    super.key,
    required this.accent,
    required this.top,
    required this.title,
    required this.speech,
    required this.actionLabel,
    required this.onAction,
    this.overline,
    this.icon,
    this.extra,
    this.audio,
  });

  @override
  State<LumiPage> createState() => _LumiPageState();
}

class _LumiPageState extends State<LumiPage> {
  final _owner = Object();
  late final AudioService _audio = widget.audio ?? AudioService();

  void _speak() => _audio.speak(widget.speech, owner: _owner);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _speak();
    });
  }

  @override
  void dispose() {
    _audio.stopSpeaking(owner: _owner);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final compact = context.isCompactLandscape || width < 760;
    final textTheme = Theme.of(context).textTheme;
    final colors = context.colors;
    final ink = Color.lerp(
      widget.accent,
      Theme.of(context).brightness == Brightness.dark
          ? Colors.white
          : Colors.black,
      0.35,
    );
    return Scaffold(
      body: PhaseScene(
        accent: widget.accent,
        child: SafeArea(
          child: Column(
            children: [
              widget.top,
              Expanded(
                child: FitToScreen(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1040),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: compact ? AppSpacing.lg : AppSpacing.xxl,
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                TalkingLumi(
                                  size: math.min(
                                    compact ? 150 : 280,
                                    width * 0.28,
                                  ),
                                  onTap: _speak,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: MascotBubble(
                                    padding: EdgeInsets.all(
                                      compact ? AppSpacing.lg : AppSpacing.xxxl,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        if (widget.overline != null)
                                          Text(
                                            widget.overline!,
                                            style: textTheme.titleMedium
                                                ?.copyWith(color: ink),
                                          ),
                                        Row(
                                          children: [
                                            if (widget.icon != null) ...[
                                              Icon(
                                                widget.icon,
                                                color: ink,
                                                size: compact ? 26 : 38,
                                              ),
                                              const SizedBox(
                                                width: AppSpacing.md,
                                              ),
                                            ],
                                            Flexible(
                                              child: Text(
                                                widget.title,
                                                style:
                                                    (compact
                                                            ? textTheme
                                                                  .titleLarge
                                                            : textTheme
                                                                  .displaySmall)
                                                        ?.copyWith(
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          color: colors
                                                              .textPrimary,
                                                        ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        SizedBox(
                                          height: compact
                                              ? AppSpacing.sm
                                              : AppSpacing.lg,
                                        ),
                                        Text(
                                          widget.speech,
                                          style:
                                              (compact
                                                      ? textTheme.bodyLarge
                                                      : textTheme.titleLarge)
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w400,
                                                    height: 1.5,
                                                  ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (widget.extra != null) ...[
                              SizedBox(
                                height: compact
                                    ? AppSpacing.md
                                    : AppSpacing.xxxl,
                              ),
                              widget.extra!,
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.xxl,
                  AppSpacing.xs,
                  AppSpacing.xxl,
                  compact ? AppSpacing.md : AppSpacing.xxxl,
                ),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: AppSpacing.lg,
                  runSpacing: AppSpacing.sm,
                  children: [
                    ValueListenableBuilder(
                      valueListenable: AudioService.state,
                      builder: (context, state, _) => AppButton.outline(
                        label: 'Oír otra vez',
                        icon: Icons.volume_up_rounded,
                        size: compact
                            ? AppButtonSize.medium
                            : AppButtonSize.large,
                        onPressed: state == SpeechState.idle ? _speak : null,
                      ),
                    ),
                    AppButton(
                      label: widget.actionLabel,
                      icon: Icons.play_arrow_rounded,
                      size: compact
                          ? AppButtonSize.medium
                          : AppButtonSize.large,
                      onPressed: widget.onAction,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
