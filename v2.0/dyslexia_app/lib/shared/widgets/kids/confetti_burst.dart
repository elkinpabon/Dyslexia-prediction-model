import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Lluvia de confeti que cae una sola vez al aparecer.
///
/// Se coloca encima de la pantalla de premio dentro de un Stack. No
/// intercepta toques y, al terminar, deja de pintar.
class ConfettiBurst extends StatefulWidget {
  final int pieces;

  const ConfettiBurst({super.key, this.pieces = 46});

  @override
  State<ConfettiBurst> createState() => _ConfettiBurstState();
}

class _ConfettiBurstState extends State<ConfettiBurst>
    with SingleTickerProviderStateMixin {
  static const Duration _duration = Duration(milliseconds: 2200);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _duration,
  )..forward();

  late final List<_Piece> _pieces = _Piece.generate(widget.pieces);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => _controller.isCompleted
              ? const SizedBox.expand()
              : CustomPaint(
                  size: Size.infinite,
                  painter: _ConfettiPainter(_pieces, _controller.value),
                ),
        ),
      ),
    );
  }
}

class _Piece {
  final double x;
  final double delay;
  final double drift;
  final double spin;
  final double size;
  final Color color;

  const _Piece(
    this.x,
    this.delay,
    this.drift,
    this.spin,
    this.size,
    this.color,
  );

  static const _palette = [
    AppColors.sunny,
    AppColors.sky,
    AppColors.grass,
    AppColors.accent,
    AppColors.activityMemory,
    AppColors.primaryLight,
  ];

  /// Siempre el mismo reparto: la celebración se ve igual cada vez.
  static List<_Piece> generate(int count) {
    final random = math.Random(7);
    return [
      for (var i = 0; i < count; i++)
        _Piece(
          random.nextDouble(),
          random.nextDouble() * 0.35,
          (random.nextDouble() - 0.5) * 0.18,
          (random.nextDouble() - 0.5) * 14,
          6 + random.nextDouble() * 7,
          _palette[i % _palette.length],
        ),
    ];
  }
}

class _ConfettiPainter extends CustomPainter {
  final List<_Piece> pieces;
  final double t;

  const _ConfettiPainter(this.pieces, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    for (final piece in pieces) {
      final local = ((t - piece.delay) / (1 - piece.delay)).clamp(0.0, 1.0);
      if (local <= 0) continue;
      // Cae acelerando y se desvanece al final.
      final y = -20 + (size.height + 40) * Curves.easeIn.transform(local);
      final x = (piece.x + piece.drift * local) * size.width;
      final alpha = local > 0.8 ? (1 - local) / 0.2 : 1.0;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(piece.spin * local);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset.zero,
            width: piece.size,
            height: piece.size * 0.55,
          ),
          const Radius.circular(2),
        ),
        Paint()..color = piece.color.withValues(alpha: alpha),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}
