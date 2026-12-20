import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Fondo estático de acceso, con ilustraciones de poco contraste en los bordes.
class BotanicalBackground extends StatelessWidget {
  final double intensity;

  const BotanicalBackground({super.key, this.intensity = 1});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    final ink = colors.onSurface.withValues(
      alpha: ((isDark ? 0.20 : 0.22) * intensity).clamp(0.0, 1.0),
    );
    final tint = ColorFilter.mode(ink, BlendMode.srcIn);

    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              colors.surface,
              Color.lerp(colors.surface, colors.secondary, 0.06)!,
            ],
          ),
        ),
        child: Stack(
          children: [
            Align(
              alignment: Alignment.bottomLeft,
              child: FractionallySizedBox(
                widthFactor: 0.20,
                heightFactor: 0.52,
                child: SvgPicture.asset(
                  'assets/illustrations/olive_branch.svg',
                  alignment: Alignment.bottomLeft,
                  colorFilter: tint,
                  excludeFromSemantics: true,
                ),
              ),
            ),
            Align(
              alignment: Alignment.topRight,
              child: FractionallySizedBox(
                widthFactor: 0.16,
                heightFactor: 0.32,
                child: SvgPicture.asset(
                  'assets/illustrations/fern_tip.svg',
                  alignment: Alignment.topRight,
                  colorFilter: tint,
                  excludeFromSemantics: true,
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomRight,
              child: FractionallySizedBox(
                widthFactor: 0.21,
                heightFactor: 0.38,
                child: SvgPicture.asset(
                  'assets/illustrations/child_reading.svg',
                  alignment: Alignment.bottomRight,
                  colorFilter: tint,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
