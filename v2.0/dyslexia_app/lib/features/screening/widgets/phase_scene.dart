import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Paisaje de cada parada: cielo, nubes y colinas del color de la fase.
///
/// Es fijo y de poco contraste: ambienta sin moverse ni competir con las
/// letras de la tarea.
class PhaseScene extends StatelessWidget {
  final Color accent;
  final Widget child;

  const PhaseScene({super.key, required this.accent, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        TweenAnimationBuilder<Color?>(
          tween: ColorTween(end: accent),
          duration: AppMotion.slow,
          builder: (context, color, _) => RepaintBoundary(
            child: CustomPaint(
              painter: _ScenePainter(
                accent: color ?? accent,
                dark: Theme.of(context).brightness == Brightness.dark,
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _ScenePainter extends CustomPainter {
  final Color accent;
  final bool dark;

  const _ScenePainter({required this.accent, required this.dark});

  @override
  void paint(Canvas canvas, Size size) {
    final base = dark ? AppColors.backgroundDark : Colors.white;
    Color tint(double amount) => Color.lerp(base, accent, amount)!;
    final area = Offset.zero & size;

    canvas.drawRect(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [tint(dark ? 0.16 : 0.26), tint(dark ? 0.06 : 0.08)],
        ).createShader(area),
    );

    // Sol en la esquina.
    final unit = size.shortestSide;
    final sun = Offset(size.width * 0.93, unit * 0.10);
    for (final (radius, alpha) in const [(0.20, 0.10), (0.13, 0.18)]) {
      canvas.drawCircle(
        sun,
        unit * radius,
        Paint()
          ..color = AppColors.sunny.withValues(alpha: dark ? alpha / 2 : alpha),
      );
    }

    final cloud = Paint()
      ..color = Colors.white.withValues(alpha: dark ? 0.04 : 0.55);
    for (final (x, y, scale) in const [
      (0.10, 0.20, 1.0),
      (0.60, 0.13, 0.7),
      (0.88, 0.42, 0.9),
    ]) {
      final center = Offset(x * size.width, y * size.height);
      final r = unit * 0.07 * scale;
      canvas.drawPath(
        Path()
          ..addOval(Rect.fromCircle(center: center, radius: r))
          ..addOval(
            Rect.fromCircle(
              center: center.translate(-r, r * .3),
              radius: r * .7,
            ),
          )
          ..addOval(
            Rect.fromCircle(
              center: center.translate(r, r * .3),
              radius: r * .75,
            ),
          ),
        cloud,
      );
    }

    void hill(double left, double top, double right, double amount) {
      final path = Path()
        ..moveTo(0, size.height)
        ..lineTo(0, size.height * left)
        ..quadraticBezierTo(
          size.width * 0.45,
          size.height * top,
          size.width,
          size.height * right,
        )
        ..lineTo(size.width, size.height)
        ..close();
      canvas.drawPath(path, Paint()..color = tint(amount));
    }

    hill(0.86, 0.70, 0.90, dark ? 0.12 : 0.17);
    hill(0.95, 0.92, 0.80, dark ? 0.18 : 0.26);
  }

  @override
  bool shouldRepaint(_ScenePainter old) =>
      old.accent != accent || old.dark != dark;
}
