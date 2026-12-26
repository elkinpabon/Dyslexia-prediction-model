import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../controllers/screening_test_controller.dart';
import '../models/screening_phase.dart';
import '../../../shared/widgets/widgets.dart';

/// El viaje del niño: siete paradas unidas por un camino que se colorea al
/// avanzar. No muestra el tiempo ni los aciertos.
class ScreeningHud extends StatelessWidget {
  final List<JourneyStop> journey;
  final ScreeningPhaseConfig current;
  final bool dense;

  const ScreeningHud({
    super.key,
    required this.journey,
    required this.current,
    this.dense = false,
  });

  @override
  Widget build(BuildContext context) {
    final index = journey.indexWhere((stop) => stop.phase == current);
    final done = journey.fold<int>(0, (sum, stop) => sum + stop.done);
    return Semantics(
      label:
          'Parada ${index + 1} de ${journey.length}. '
          '$done de ${ScreeningPhases.totalTasks} tareas hechas',
      child: ExcludeSemantics(
        child: Row(
          children: [
            for (final (i, stop) in journey.indexed) ...[
              if (i > 0)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: AnimatedProgressBar(
                      value: i <= index ? 1 : 0,
                      color: AppColors.primary,
                      height: 5,
                    ),
                  ),
                ),
              _Stop(stop: stop, current: i == index, dense: dense),
            ],
          ],
        ),
      ),
    );
  }
}

class _Stop extends StatelessWidget {
  final JourneyStop stop;
  final bool current;
  final bool dense;

  const _Stop({required this.stop, required this.current, required this.dense});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final complete = stop.done >= stop.phase.taskCount;
    final size = (dense ? 30.0 : 40.0) * (current ? 1.25 : 1);
    final accent = Color.lerp(stop.phase.accent, Colors.black, 0.18)!;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: complete ? accent : colors.surface,
              border: Border.all(color: colors.border, width: 2),
            ),
            child: Icon(
              complete ? Icons.star_rounded : stop.phase.icon,
              size: size * 0.52,
              color: complete
                  ? Colors.white
                  : current
                  ? accent
                  : colors.textSecondary.withValues(alpha: 0.55),
            ),
          ),
          // Anillo con las tareas hechas en la parada actual.
          if (current)
            TweenAnimationBuilder<double>(
              tween: Tween(end: stop.done / stop.phase.taskCount),
              duration: AppMotion.slow,
              builder: (context, value, _) => CustomPaint(
                painter: _RingPainter(value: value, color: accent),
              ),
            ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double value;
  final Color color;

  const _RingPainter({required this.value, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final rect = (Offset.zero & size).deflate(2);
    canvas.drawOval(rect, paint..color = color.withValues(alpha: 0.25));
    if (value > 0) {
      canvas.drawArc(
        rect,
        -1.5708,
        6.2832 * value,
        false,
        paint..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.color != color;
}
