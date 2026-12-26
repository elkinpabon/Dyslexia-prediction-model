import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Tren con una letra por vagón. Un vagón con `null` va vacío.
class LetterTrain extends StatelessWidget {
  final List<String?> letters;
  final Color accent;

  /// Lado de cada vagón.
  final double wagon;

  /// Vagón cuya letra está diciendo Lumi.
  final int? active;

  const LetterTrain({
    super.key,
    required this.letters,
    required this.accent,
    required this.wagon,
    this.active,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final dark = Color.lerp(accent, Colors.black, 0.35)!;
    final wheel = wagon * 0.24;
    Widget onWheels(Widget body, double width) => SizedBox(
      width: width,
      height: wagon + wheel * 0.62,
      child: Stack(
        children: [
          SizedBox(width: width, height: wagon, child: body),
          for (final left in [width * 0.14, width * 0.86 - wheel])
            Positioned(
              left: left,
              bottom: 0,
              child: Container(
                width: wheel,
                height: wheel,
                decoration: BoxDecoration(
                  color: AppColors.sunny,
                  shape: BoxShape.circle,
                  border: Border.all(color: dark, width: wheel * 0.2),
                ),
              ),
            ),
        ],
      ),
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        onWheels(
          CustomPaint(
            painter: _EnginePainter(color: accent, dark: dark),
          ),
          wagon * 1.15,
        ),
        for (final (index, letter) in letters.indexed) ...[
          Container(width: wagon * 0.12, height: 5, color: dark),
          onWheels(
            AnimatedContainer(
              duration: AppMotion.base,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: index == active
                    ? AppColors.sunny
                    : letter == null
                    ? Color.lerp(colors.surface, accent, 0.18)
                    : colors.surface,
                borderRadius: BorderRadius.circular(wagon * 0.18),
                border: Border.all(
                  color: index == active ? dark : accent,
                  width: wagon * 0.045,
                ),
              ),
              child: Text(
                letter?.toUpperCase() ?? '',
                style: TextStyle(
                  fontSize: wagon * 0.52,
                  height: 1.1,
                  fontWeight: FontWeight.w800,
                  color: index == active
                      ? AppColors.textPrimaryLight
                      : colors.textPrimary,
                ),
              ),
            ),
            wagon,
          ),
        ],
      ],
    );
  }
}

class _EnginePainter extends CustomPainter {
  final Color color;
  final Color dark;

  const _EnginePainter({required this.color, required this.dark});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    void box(double l, double t, double r, double b, Color c, [double k = .1]) {
      canvas.drawRRect(
        RRect.fromLTRBR(l * w, t * h, r * w, b * h, Radius.circular(k * h)),
        Paint()..color = c,
      );
    }

    // Mira a la izquierda: tira de los vagones, que se leen después.
    box(0.16, 0.16, 0.32, 0.55, dark);
    box(0.11, 0.10, 0.37, 0.24, dark);
    box(0.02, 0.42, 0.72, 1, color, .2);
    box(0.54, 0.10, 0.98, 1, color, .12);
    box(0.48, 0.04, 1, 0.18, dark);
    box(0.63, 0.28, 0.89, 0.54, Colors.white, .06);
    canvas.drawCircle(
      Offset(0.13 * w, 0.62 * h),
      0.075 * h,
      Paint()..color = AppColors.sunny,
    );
  }

  @override
  bool shouldRepaint(_EnginePainter old) =>
      old.color != color || old.dark != dark;
}
