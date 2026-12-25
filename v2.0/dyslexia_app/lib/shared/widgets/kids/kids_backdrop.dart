import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Fondo infantil: nubes suaves, estrellitas y puntos de color.
///
/// Es decoración de las pantallas de menú, explicación y premio. Va muy
/// tenue y solo en los bordes, y no se usa durante las tareas: ahí nada debe
/// competir con las letras.
class KidsBackdrop extends StatelessWidget {
  final Color accent;

  const KidsBackdrop({super.key, this.accent = AppColors.primary});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: CustomPaint(
          size: Size.infinite,
          painter: _BackdropPainter(accent: accent, dark: dark),
        ),
      ),
    );
  }
}

class _BackdropPainter extends CustomPainter {
  final Color accent;
  final bool dark;

  const _BackdropPainter({required this.accent, required this.dark});

  // Posiciones relativas (x, y, tamaño) fijas: el fondo es siempre igual.
  static const _clouds = [
    (0.10, 0.16, 1.0),
    (0.86, 0.10, 0.8),
    (0.93, 0.72, 1.1),
    (0.05, 0.86, 0.9),
  ];
  static const _stars = [
    (0.24, 0.08, 1.0),
    (0.70, 0.20, 0.7),
    (0.96, 0.40, 0.9),
    (0.03, 0.50, 0.8),
    (0.80, 0.92, 1.0),
    (0.30, 0.95, 0.7),
    (0.55, 0.05, 0.6),
  ];
  static const _dots = [
    (0.16, 0.34, 0),
    (0.90, 0.26, 1),
    (0.62, 0.93, 2),
    (0.02, 0.70, 3),
    (0.42, 0.03, 1),
    (0.98, 0.58, 0),
  ];
  static const _palette = [
    AppColors.sunny,
    AppColors.sky,
    AppColors.grass,
    AppColors.accent,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final unit = math.min(size.shortestSide / 4, 110.0);
    Offset at(double x, double y) => Offset(x * size.width, y * size.height);

    final cloud = Paint()
      ..color = (dark ? Colors.white : Color.lerp(accent, Colors.white, 0.55)!)
          .withValues(alpha: dark ? 0.05 : 0.22);
    for (final (x, y, scale) in _clouds) {
      final c = at(x, y);
      final r = unit * 0.42 * scale;
      // Una sola figura: si se pintan por separado, los círculos se
      // oscurecen donde se pisan.
      final shape = Path()
        ..addOval(Rect.fromCircle(center: c, radius: r))
        ..addOval(
          Rect.fromCircle(
            center: c + Offset(-r * 0.95, r * 0.25),
            radius: r * 0.72,
          ),
        )
        ..addOval(
          Rect.fromCircle(
            center: c + Offset(r * 0.95, r * 0.22),
            radius: r * 0.78,
          ),
        )
        ..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(
              c.dx - r * 1.6,
              c.dy + r * 0.15,
              c.dx + r * 1.7,
              c.dy + r * 0.98,
            ),
            Radius.circular(r * 0.5),
          ),
        );
      canvas.drawPath(shape, cloud);
    }

    final star = Paint()
      ..color = AppColors.sunny.withValues(alpha: dark ? 0.35 : 0.55);
    for (final (x, y, scale) in _stars) {
      _sparkle(canvas, at(x, y), unit * 0.13 * scale, star);
    }

    for (final (x, y, index) in _dots) {
      canvas.drawCircle(
        at(x, y),
        unit * 0.055,
        Paint()..color = _palette[index].withValues(alpha: dark ? 0.30 : 0.40),
      );
    }
  }

  /// Destello de cuatro puntas.
  void _sparkle(Canvas canvas, Offset c, double r, Paint paint) {
    final path = Path()..moveTo(c.dx, c.dy - r);
    const pinch = 0.28;
    for (var i = 1; i <= 8; i++) {
      final angle = -math.pi / 2 + i * math.pi / 4;
      final radius = i.isOdd ? r * pinch : r;
      path.lineTo(
        c.dx + radius * math.cos(angle),
        c.dy + radius * math.sin(angle),
      );
    }
    canvas.drawPath(path..close(), paint);
  }

  @override
  bool shouldRepaint(_BackdropPainter old) =>
      old.accent != accent || old.dark != dark;
}
