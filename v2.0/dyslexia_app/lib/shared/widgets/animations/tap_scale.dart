import 'package:flutter/material.dart';

import '../../../core/theme/app_motion.dart';
import '../../../data/services/audio/sound_effects.dart';

/// Feedback táctil universal: encoge sutilmente el hijo mientras se presiona
/// y suena un «pop» al tocar. El sonido es el mismo en toda la app, también
/// en el cribado, donde no depende de si la respuesta es correcta.
///
/// Implementado con [AnimatedScale] (animación implícita, sin controller)
/// para minimizar coste. Úsalo alrededor de cards y botones custom.
class TapScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;

  const TapScale({
    super.key,
    required this.child,
    this.onTap,
    this.pressedScale = 0.97,
  });

  @override
  State<TapScale> createState() => _TapScaleState();
}

class _TapScaleState extends State<TapScale> {
  bool _pressed = false;

  void _onTap() {
    SoundEffects.play(Sfx.tap);
    widget.onTap?.call();
  }

  void _setPressed(bool value) {
    if (_pressed != value && mounted) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => _setPressed(true) : null,
      onTapUp: enabled ? (_) => _setPressed(false) : null,
      onTapCancel: enabled ? () => _setPressed(false) : null,
      onTap: enabled ? _onTap : null,
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: AppMotion.fast,
        curve: AppMotion.standard,
        child: widget.child,
      ),
    );
  }
}
