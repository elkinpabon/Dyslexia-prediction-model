import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Fondo infantil para las pantallas de acceso: degradado suave, nubes,
/// estrellas y siluetas de niños jugando con juguetes y letras.
///
/// Está pensado para quedar detrás del contenido (no intercepta toques) y
/// mantiene un contraste bajo para no restar legibilidad a los formularios.
class KidsBackground extends StatelessWidget {
  final double intensity;

  const KidsBackground({super.key, this.intensity = 1});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? const [
                    Color(0xFF12162B),
                    Color(0xFF1B2140),
                    Color(0xFF151B31),
                  ]
                : const [
                    Color(0xFFF2F5FF),
                    Color(0xFFFDF6EF),
                    Color(0xFFEDFAF7),
                  ],
          ),
        ),
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _KidsScenePainter(isDark: isDark, intensity: intensity),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}

class _KidsScenePainter extends CustomPainter {
  final bool isDark;
  final double intensity;

  _KidsScenePainter({required this.isDark, required this.intensity});

  Color _tone(Color color, double alpha) =>
      color.withValues(alpha: (alpha * intensity).clamp(0.0, 1.0));

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;
    final unit = math.min(h / 420, w / 620).clamp(0.5, 1.6);

    // Manchas de color muy suaves en las esquinas.
    canvas.drawCircle(
      Offset(w * 0.08, h * 0.10),
      150 * unit,
      Paint()..color = _tone(AppColors.primary, isDark ? 0.20 : 0.10),
    );
    canvas.drawCircle(
      Offset(w * 0.94, h * 0.86),
      170 * unit,
      Paint()..color = _tone(AppColors.secondary, isDark ? 0.16 : 0.09),
    );
    canvas.drawCircle(
      Offset(w * 0.72, h * 0.06),
      90 * unit,
      Paint()..color = _tone(AppColors.accent, isDark ? 0.16 : 0.08),
    );

    // Arcoíris tenue en la esquina superior izquierda.
    _drawRainbow(
      canvas,
      Offset(w * 0.10, h * 0.96),
      170 * unit,
      10 * unit,
      intensity,
    );

    // Nubes y estrellas repartidas por el cielo.
    _drawCloud(
      canvas,
      Offset(w * 0.14, h * 0.20),
      26 * unit,
      _tone(AppColors.sky, isDark ? 0.18 : 0.18),
    );
    _drawCloud(
      canvas,
      Offset(w * 0.88, h * 0.18),
      22 * unit,
      _tone(AppColors.primaryLight, isDark ? 0.18 : 0.16),
    );
    _drawCloud(
      canvas,
      Offset(w * 0.52, h * 0.10),
      18 * unit,
      _tone(AppColors.secondary, isDark ? 0.14 : 0.14),
    );

    const stars = [
      (Offset(0.05, 0.32), 9.0, AppColors.warning),
      (Offset(0.20, 0.08), 7.0, AppColors.accent),
      (Offset(0.36, 0.22), 6.0, AppColors.secondary),
      (Offset(0.63, 0.16), 7.0, AppColors.sunny),
      (Offset(0.79, 0.30), 6.0, AppColors.accent),
      (Offset(0.95, 0.42), 8.0, AppColors.warning),
      (Offset(0.03, 0.68), 6.0, AppColors.secondary),
      (Offset(0.98, 0.72), 7.0, AppColors.primaryLight),
    ];
    for (final (position, radius, color) in stars) {
      _drawSparkle(
        canvas,
        Offset(position.dx * w, position.dy * h),
        radius * unit,
        _tone(color, isDark ? 0.55 : 0.45),
      );
    }

    // Letras sueltas que invitan a jugar con el abecedario.
    _drawLetter(
      canvas,
      'A',
      Offset(w * 0.29, h * 0.38),
      26 * unit,
      _tone(AppColors.primary, isDark ? 0.20 : 0.13),
      -0.18,
    );
    _drawLetter(
      canvas,
      'b',
      Offset(w * 0.69, h * 0.44),
      24 * unit,
      _tone(AppColors.secondary, isDark ? 0.20 : 0.13),
      0.14,
    );
    _drawLetter(
      canvas,
      'C',
      Offset(w * 0.91, h * 0.58),
      22 * unit,
      _tone(AppColors.accent, isDark ? 0.20 : 0.13),
      -0.10,
    );

    // Colinas suaves en la parte inferior.
    final backHill = Path()
      ..moveTo(0, h)
      ..lineTo(0, h - 26 * unit)
      ..quadraticBezierTo(w * 0.28, h - 52 * unit, w * 0.55, h - 24 * unit)
      ..quadraticBezierTo(w * 0.80, h - 4 * unit, w, h - 30 * unit)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(
      backHill,
      Paint()..color = _tone(AppColors.secondary, isDark ? 0.12 : 0.08),
    );
    final frontHill = Path()
      ..moveTo(0, h)
      ..lineTo(0, h - 12 * unit)
      ..quadraticBezierTo(w * 0.35, h - 34 * unit, w * 0.68, h - 14 * unit)
      ..quadraticBezierTo(w * 0.86, h - 4 * unit, w, h - 14 * unit)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(
      frontHill,
      Paint()..color = _tone(AppColors.primary, isDark ? 0.10 : 0.06),
    );

    // Cohete de juguete flotando en el cielo.
    _drawRocket(
      canvas,
      Offset(w * 0.07, h * 0.47),
      0.85 * unit,
      -0.28,
      _tone(AppColors.accent, isDark ? 0.42 : 0.34),
      _tone(AppColors.sky, isDark ? 0.45 : 0.38),
      _tone(Colors.white, isDark ? 0.55 : 0.75),
    );

    final baseY = h - 8 * unit;

    // Grupo izquierdo: niña con globo, osito, pelota y bloques.
    final leftBody = _tone(AppColors.primary, isDark ? 0.34 : 0.25);
    final leftHair = _tone(AppColors.primaryDark, isDark ? 0.44 : 0.34);
    _drawBlocks(canvas, Offset(24 * unit, baseY), 0.9 * unit, [
      _tone(AppColors.accent, isDark ? 0.38 : 0.30),
      _tone(AppColors.sunny, isDark ? 0.40 : 0.34),
      _tone(AppColors.secondary, isDark ? 0.38 : 0.30),
    ], _tone(Colors.white, isDark ? 0.72 : 0.85));
    _drawChildWithBalloon(
      canvas,
      Offset(110 * unit, baseY),
      0.95 * unit,
      leftBody,
      leftHair,
      _tone(AppColors.accent, isDark ? 0.55 : 0.46),
      _tone(AppColors.accent, isDark ? 0.55 : 0.45),
    );
    _drawTeddy(
      canvas,
      Offset(182 * unit, baseY),
      0.9 * unit,
      _tone(AppColors.warning, isDark ? 0.38 : 0.30),
      _tone(AppColors.sunny, isDark ? 0.46 : 0.40),
      _tone(Colors.white, isDark ? 0.60 : 0.75),
    );
    _drawBall(
      canvas,
      Offset(240 * unit, baseY - 20 * unit),
      20 * unit,
      _tone(AppColors.secondary, isDark ? 0.46 : 0.36),
      _tone(Colors.white, isDark ? 0.65 : 0.80),
    );

    // Grupo derecho: niño con cometa, osito, pelota y bloques.
    final rightBody = _tone(AppColors.activityVisual, isDark ? 0.36 : 0.26);
    final rightHair = _tone(AppColors.primaryDark, isDark ? 0.44 : 0.34);
    _drawBlocks(
      canvas,
      Offset(w - 86 * unit, baseY),
      0.9 * unit,
      [
        _tone(AppColors.sky, isDark ? 0.40 : 0.32),
        _tone(AppColors.activityMemory, isDark ? 0.40 : 0.32),
        _tone(AppColors.sunny, isDark ? 0.40 : 0.34),
      ],
      _tone(Colors.white, isDark ? 0.72 : 0.85),
    );
    _drawChildWithKite(
      canvas,
      Offset(w - 112 * unit, baseY),
      0.95 * unit,
      rightBody,
      rightHair,
      _tone(AppColors.warning, isDark ? 0.55 : 0.46),
      _tone(AppColors.accent, isDark ? 0.55 : 0.46),
      _tone(Colors.white, isDark ? 0.55 : 0.70),
    );
    _drawTeddy(
      canvas,
      Offset(w - 184 * unit, baseY),
      0.9 * unit,
      _tone(AppColors.activityMemory, isDark ? 0.36 : 0.28),
      _tone(AppColors.accent, isDark ? 0.44 : 0.36),
      _tone(Colors.white, isDark ? 0.60 : 0.75),
    );
    _drawBall(
      canvas,
      Offset(w - 242 * unit, baseY - 20 * unit),
      20 * unit,
      _tone(AppColors.warning, isDark ? 0.46 : 0.36),
      _tone(Colors.white, isDark ? 0.65 : 0.80),
    );
  }

  void _drawRainbow(
    Canvas canvas,
    Offset center,
    double radius,
    double stroke,
    double intensity,
  ) {
    const colors = [
      AppColors.accent,
      AppColors.warning,
      AppColors.secondary,
      AppColors.sky,
      AppColors.primary,
    ];
    for (var i = 0; i < colors.length; i++) {
      final r = radius - i * stroke;
      if (r <= 0) continue;
      final paint = Paint()
        ..color = _tone(colors[i], isDark ? 0.20 : 0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: r),
        math.pi,
        math.pi,
        false,
        paint,
      );
    }
  }

  void _drawCloud(Canvas canvas, Offset center, double radius, Color color) {
    final paint = Paint()..color = color;
    canvas.drawCircle(center, radius, paint);
    canvas.drawCircle(
      Offset(center.dx - radius * 0.95, center.dy + radius * 0.25),
      radius * 0.72,
      paint,
    );
    canvas.drawCircle(
      Offset(center.dx + radius * 0.95, center.dy + radius * 0.22),
      radius * 0.78,
      paint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(center.dx, center.dy + radius * 0.55),
          width: radius * 2.7,
          height: radius * 0.95,
        ),
        Radius.circular(radius * 0.5),
      ),
      paint,
    );
  }

  void _drawSparkle(Canvas canvas, Offset center, double radius, Color color) {
    final path = Path()
      ..moveTo(center.dx, center.dy - radius)
      ..quadraticBezierTo(
        center.dx + radius * 0.18,
        center.dy - radius * 0.18,
        center.dx + radius,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx + radius * 0.18,
        center.dy + radius * 0.18,
        center.dx,
        center.dy + radius,
      )
      ..quadraticBezierTo(
        center.dx - radius * 0.18,
        center.dy + radius * 0.18,
        center.dx - radius,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx - radius * 0.18,
        center.dy - radius * 0.18,
        center.dx,
        center.dy - radius,
      )
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _drawLetter(
    Canvas canvas,
    String letter,
    Offset center,
    double fontSize,
    Color color,
    double angle,
  ) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    _paintCenteredText(
      canvas,
      letter,
      Offset.zero,
      fontSize,
      color,
      FontWeight.w800,
    );
    canvas.restore();
  }

  void _paintCenteredText(
    Canvas canvas,
    String text,
    Offset center,
    double fontSize,
    Color color,
    FontWeight weight,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: weight,
          color: color,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      Offset(center.dx - painter.width / 2, center.dy - painter.height / 2),
    );
  }

  void _drawRocket(
    Canvas canvas,
    Offset center,
    double scale,
    double angle,
    Color body,
    Color accent,
    Color window,
  ) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    canvas.scale(scale);
    final bodyPaint = Paint()..color = body;
    final accentPaint = Paint()..color = accent;

    final bodyPath = Path()
      ..moveTo(0, -48)
      ..quadraticBezierTo(22, -20, 17, 22)
      ..lineTo(-17, 22)
      ..quadraticBezierTo(-22, -20, 0, -48)
      ..close();
    canvas.drawPath(bodyPath, bodyPaint);

    final leftFin = Path()
      ..moveTo(-14, 4)
      ..lineTo(-31, 27)
      ..lineTo(-15, 22)
      ..close();
    final rightFin = Path()
      ..moveTo(14, 4)
      ..lineTo(31, 27)
      ..lineTo(15, 22)
      ..close();
    canvas.drawPath(leftFin, accentPaint);
    canvas.drawPath(rightFin, accentPaint);

    final flame = Path()
      ..moveTo(-9, 24)
      ..quadraticBezierTo(-2, 35, 0, 46)
      ..quadraticBezierTo(2, 35, 9, 24)
      ..close();
    canvas.drawPath(flame, accentPaint);

    canvas.drawCircle(const Offset(0, -10), 8, Paint()..color = window);
    canvas.drawCircle(
      const Offset(0, -10),
      5,
      Paint()..color = accent.withValues(alpha: 0.55),
    );
    canvas.restore();
  }

  void _drawBlocks(
    Canvas canvas,
    Offset origin,
    double scale,
    List<Color> colors,
    Color letterColor,
  ) {
    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    canvas.scale(scale);
    const blockSize = 30.0;
    final blocks = [
      (const Rect.fromLTWH(0, -30, blockSize, blockSize), 'A', colors[0]),
      (const Rect.fromLTWH(32, -30, blockSize, blockSize), 'B', colors[1]),
      (const Rect.fromLTWH(16, -62, blockSize, blockSize), 'C', colors[2]),
    ];
    for (final (rect, letter, color) in blocks) {
      final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(7));
      canvas.drawRRect(rrect, Paint()..color = color);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect.deflate(3), const Radius.circular(5)),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.14)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
      _paintCenteredText(
        canvas,
        letter,
        rect.center,
        17,
        letterColor,
        FontWeight.w800,
      );
    }
    canvas.restore();
  }

  void _drawBall(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
    Color seamColor,
  ) {
    canvas.drawCircle(center, radius, Paint()..color = color);
    final paint = Paint()
      ..color = seamColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.8, radius * 0.13)
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * 0.58),
      -math.pi / 2,
      math.pi,
      false,
      paint,
    );
    canvas.drawLine(
      Offset(center.dx - radius * 0.92, center.dy),
      Offset(center.dx + radius * 0.92, center.dy),
      paint,
    );
    canvas.drawCircle(center, radius * 0.18, Paint()..color = seamColor);
  }

  void _drawTeddy(
    Canvas canvas,
    Offset ground,
    double scale,
    Color color,
    Color accent,
    Color detail,
  ) {
    canvas.save();
    canvas.translate(ground.dx, ground.dy);
    canvas.scale(scale);
    final paint = Paint()..color = color;
    final accentPaint = Paint()..color = accent;

    // Orejas.
    canvas.drawCircle(const Offset(-17, -80), 8.5, paint);
    canvas.drawCircle(const Offset(17, -80), 8.5, paint);
    canvas.drawCircle(const Offset(-17, -80), 4, accentPaint);
    canvas.drawCircle(const Offset(17, -80), 4, accentPaint);

    // Cuerpo, brazos y piernas.
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, -30), width: 50, height: 58),
      paint,
    );
    canvas.drawCircle(const Offset(-25, -33), 11, paint);
    canvas.drawCircle(const Offset(25, -33), 11, paint);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(-15, -7), width: 26, height: 15),
      paint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(15, -7), width: 26, height: 15),
      paint,
    );

    // Cabeza y hocico.
    canvas.drawCircle(const Offset(0, -59), 21, paint);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, -54), width: 19, height: 15),
      accentPaint,
    );
    // Ojos y nariz.
    final detailPaint = Paint()..color = detail;
    canvas.drawCircle(const Offset(-9, -63), 2.2, detailPaint);
    canvas.drawCircle(const Offset(9, -63), 2.2, detailPaint);
    canvas.drawCircle(const Offset(0, -57), 3.2, detailPaint);
    // Moño.
    final bowLeft = Path()
      ..moveTo(0, -41)
      ..lineTo(-11, -47)
      ..lineTo(-11, -35)
      ..close();
    final bowRight = Path()
      ..moveTo(0, -41)
      ..lineTo(11, -47)
      ..lineTo(11, -35)
      ..close();
    canvas.drawPath(bowLeft, accentPaint);
    canvas.drawPath(bowRight, accentPaint);
    canvas.restore();
  }

  void _drawChildWithBalloon(
    Canvas canvas,
    Offset ground,
    double scale,
    Color body,
    Color hair,
    Color balloon,
    Color stringColor,
  ) {
    canvas.save();
    canvas.translate(ground.dx, ground.dy);
    canvas.scale(scale);
    final bodyPaint = Paint()..color = body;
    final hairPaint = Paint()..color = hair;
    final stroke = Paint()
      ..color = body
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;

    // Piernas y zapatos.
    canvas.drawLine(const Offset(-9, -52), const Offset(-9, -8), stroke);
    canvas.drawLine(const Offset(9, -52), const Offset(9, -8), stroke);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(-13, -5), width: 20, height: 9),
      bodyPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(13, -5), width: 20, height: 9),
      bodyPaint,
    );

    // Vestido.
    final dress = Path()
      ..moveTo(-15, -100)
      ..quadraticBezierTo(0, -106, 15, -100)
      ..lineTo(12, -74)
      ..quadraticBezierTo(30, -58, 30, -45)
      ..quadraticBezierTo(0, -37, -30, -45)
      ..quadraticBezierTo(-30, -58, -12, -74)
      ..close();
    canvas.drawPath(dress, bodyPaint);

    // Brazos y manos.
    canvas.drawLine(const Offset(-14, -94), const Offset(-32, -72), stroke);
    canvas.drawLine(const Offset(14, -94), const Offset(34, -112), stroke);
    canvas.drawCircle(const Offset(-32, -72), 5, bodyPaint);
    canvas.drawCircle(const Offset(34, -112), 5, bodyPaint);

    // Cabeza y pelo.
    canvas.drawCircle(const Offset(0, -120), 20, bodyPaint);
    canvas.drawArc(
      Rect.fromCircle(center: const Offset(0, -120), radius: 17),
      math.pi,
      math.pi,
      false,
      Paint()
        ..color = hair
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(const Offset(-22, -126), 9, hairPaint);
    canvas.drawCircle(const Offset(-28, -108), 8, hairPaint);

    // Hilo y globo.
    final string = Path()
      ..moveTo(34, -112)
      ..quadraticBezierTo(46, -132, 52, -152);
    canvas.drawPath(
      string,
      Paint()
        ..color = stringColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round,
    );
    final balloonPaint = Paint()..color = balloon;
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(54, -174), width: 36, height: 44),
      balloonPaint,
    );
    final knot = Path()
      ..moveTo(54, -152)
      ..lineTo(50, -145)
      ..lineTo(58, -145)
      ..close();
    canvas.drawPath(knot, balloonPaint);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(47, -184), width: 8, height: 12),
      Paint()..color = Colors.white.withValues(alpha: 0.35),
    );
    canvas.restore();
  }

  void _drawChildWithKite(
    Canvas canvas,
    Offset ground,
    double scale,
    Color body,
    Color hair,
    Color kiteColor,
    Color kiteAccent,
    Color stringColor,
  ) {
    canvas.save();
    canvas.translate(ground.dx, ground.dy);
    canvas.scale(scale);
    final bodyPaint = Paint()..color = body;
    final hairPaint = Paint()..color = hair;
    final stroke = Paint()
      ..color = body
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;

    // Piernas y zapatos.
    canvas.drawLine(const Offset(-10, -55), const Offset(-12, -8), stroke);
    canvas.drawLine(const Offset(10, -55), const Offset(12, -8), stroke);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(-15, -5), width: 20, height: 9),
      bodyPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(15, -5), width: 20, height: 9),
      bodyPaint,
    );

    // Torso.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(-17, -102, 17, -50),
        const Radius.circular(12),
      ),
      bodyPaint,
    );

    // Brazos y manos.
    canvas.drawLine(const Offset(-15, -95), const Offset(-32, -74), stroke);
    canvas.drawLine(const Offset(15, -95), const Offset(30, -112), stroke);
    canvas.drawCircle(const Offset(-32, -74), 5, bodyPaint);
    canvas.drawCircle(const Offset(30, -112), 5, bodyPaint);

    // Cabeza y pelo.
    canvas.drawCircle(const Offset(0, -120), 20, bodyPaint);
    canvas.drawArc(
      Rect.fromCircle(center: const Offset(0, -121), radius: 18),
      math.pi * 1.05,
      math.pi * 0.75,
      false,
      Paint()
        ..color = hair
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(const Offset(-15, -136), 7, hairPaint);
    canvas.drawCircle(const Offset(1, -141), 6, hairPaint);

    // Cometa y su hilo.
    final string = Path()
      ..moveTo(30, -112)
      ..quadraticBezierTo(52, -132, 72, -156);
    canvas.drawPath(
      string,
      Paint()
        ..color = stringColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round,
    );
    const kiteCenter = Offset(84, -182);
    final kite = Path()
      ..moveTo(kiteCenter.dx, kiteCenter.dy - 34)
      ..lineTo(kiteCenter.dx + 24, kiteCenter.dy)
      ..lineTo(kiteCenter.dx, kiteCenter.dy + 38)
      ..lineTo(kiteCenter.dx - 24, kiteCenter.dy)
      ..close();
    canvas.drawPath(kite, Paint()..color = kiteColor);
    final rightHalf = Path()
      ..moveTo(kiteCenter.dx, kiteCenter.dy - 34)
      ..lineTo(kiteCenter.dx + 24, kiteCenter.dy)
      ..lineTo(kiteCenter.dx, kiteCenter.dy + 38)
      ..close();
    canvas.drawPath(
      rightHalf,
      Paint()..color = kiteAccent.withValues(alpha: 0.75),
    );
    // Cola con moños.
    final tail = Path()
      ..moveTo(kiteCenter.dx, kiteCenter.dy + 38)
      ..quadraticBezierTo(
        kiteCenter.dx - 14,
        kiteCenter.dy + 54,
        kiteCenter.dx + 4,
        kiteCenter.dy + 66,
      )
      ..quadraticBezierTo(
        kiteCenter.dx + 18,
        kiteCenter.dy + 74,
        kiteCenter.dx + 12,
        kiteCenter.dy + 84,
      );
    canvas.drawPath(
      tail,
      Paint()
        ..color = stringColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round,
    );
    for (final offset in const [Offset(6, 60), Offset(15, 76)]) {
      final bowCenter = Offset(
        kiteCenter.dx + offset.dx,
        kiteCenter.dy + offset.dy,
      );
      final bow = Path()
        ..moveTo(bowCenter.dx - 7, bowCenter.dy - 4)
        ..lineTo(bowCenter.dx, bowCenter.dy)
        ..lineTo(bowCenter.dx - 7, bowCenter.dy + 4)
        ..close()
        ..moveTo(bowCenter.dx + 7, bowCenter.dy - 4)
        ..lineTo(bowCenter.dx, bowCenter.dy)
        ..lineTo(bowCenter.dx + 7, bowCenter.dy + 4)
        ..close();
      canvas.drawPath(bow, Paint()..color = kiteAccent);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _KidsScenePainter oldDelegate) =>
      oldDelegate.isDark != isDark || oldDelegate.intensity != intensity;
}
