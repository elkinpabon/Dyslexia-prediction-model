import 'package:flutter/material.dart';

import '../../../core/theme/app_motion.dart';

/// Entrada de contenido: fade + deslizamiento sutil, con retardo opcional.
///
/// Usa [TweenAnimationBuilder] (implícita, se dispara una sola vez al montar)
/// y no reconstruye al hijo: el subtree se pasa como `child`.
class FadeSlideIn extends StatelessWidget {
  final Widget child;
  final Duration delay;
  final Duration duration;
  final Offset offset;

  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = AppMotion.slow,
    this.offset = const Offset(0, 16),
  });

  /// Variante para listas: retardo escalonado según el índice.
  FadeSlideIn.staggered({
    super.key,
    required this.child,
    required int index,
    this.duration = AppMotion.slow,
    this.offset = const Offset(0, 16),
  }) : delay = AppMotion.stagger(index);

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: delay + duration,
      curve: Interval(
        delay.inMilliseconds / (delay + duration).inMilliseconds.clamp(1, 1 << 30),
        1,
        curve: AppMotion.standard,
      ),
      child: child,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(offset.dx * (1 - value), offset.dy * (1 - value)),
          child: child,
        ),
      ),
    );
  }
}
