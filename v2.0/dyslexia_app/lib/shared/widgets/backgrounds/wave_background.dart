import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Fondo estático con ondas suaves de los colores de marca.
///
/// Se dibuja una sola vez (sin animación) y no recibe toques, así que puede
/// ir detrás de cualquier pantalla sin distraer ni restar rendimiento.
class WaveBackground extends StatelessWidget {
  const WaveBackground({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _WavePainter(strength: dark ? 1.5 : 1),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  const _WavePainter({required this.strength});

  /// En tema oscuro los mismos colores necesitan algo más de opacidad.
  final double strength;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    Paint fill(Color color, double alpha) =>
        Paint()..color = color.withValues(alpha: alpha * strength);

    // Burbujas de las esquinas superiores.
    canvas.drawCircle(
      Offset(w * 0.94, -h * 0.06),
      h * 0.38,
      fill(AppColors.primary, 0.07),
    );
    canvas.drawCircle(
      Offset(w * 0.80, h * 0.05),
      h * 0.10,
      fill(AppColors.sunny, 0.16),
    );
    canvas.drawCircle(
      Offset(-w * 0.02, h * 0.30),
      h * 0.16,
      fill(AppColors.secondary, 0.07),
    );

    // Tres ondas superpuestas en la parte baja.
    void wave(double level, double swing, Color color, double alpha) {
      final y = h * level, a = h * swing;
      final path = Path()
        ..moveTo(0, y)
        ..quadraticBezierTo(w * 0.22, y - a, w * 0.48, y)
        ..quadraticBezierTo(w * 0.76, y + a, w, y - a * 0.6)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close();
      canvas.drawPath(path, fill(color, alpha));
    }

    wave(0.70, 0.085, AppColors.sky, 0.10);
    wave(0.80, -0.070, AppColors.secondary, 0.10);
    wave(0.89, 0.055, AppColors.primary, 0.11);
  }

  @override
  bool shouldRepaint(_WavePainter oldDelegate) =>
      oldDelegate.strength != strength;
}
