import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/services/audio/audio_service.dart';

/// Estado de ánimo de [KidsMascot].
enum MascotMood {
  /// Sonríe con los brazos abajo: saludo y explicaciones.
  happy,

  /// Brazos arriba y boca abierta: celebración.
  cheer,

  /// Mira hacia arriba con la boca pequeña: «vamos a pensar».
  think,
}

/// Lumi, la mascota de la app: un personaje redondo con una antena que
/// termina en una luz. Acompaña al niño en las explicaciones y celebra con
/// él al terminar.
///
/// Está dibujada con [CustomPainter]: no necesita imágenes y se adapta a
/// cualquier tamaño y al tema oscuro. Entra con un rebote único (sin
/// animaciones en bucle, que distraen durante la tarea).
class KidsMascot extends StatelessWidget {
  final double size;
  final MascotMood mood;

  /// Color del cuerpo. Por defecto el de la marca.
  final Color color;

  const KidsMascot({
    super.key,
    this.size = 96,
    this.mood = MascotMood.happy,
    this.color = AppColors.primary,
  });

  static const Duration _popDuration = Duration(milliseconds: 650);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: 'Lumi, la mascota',
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.6, end: 1),
        duration: _popDuration,
        curve: AppMotion.playful,
        builder: (context, scale, child) =>
            Transform.scale(scale: scale, child: child),
        child: CustomPaint(
          size: Size.square(size),
          painter: MascotPainter(mood: mood, color: color),
        ),
      ),
    );
  }
}

/// Lumi cuando es ella quien habla: mueve la boca y saluda con la mano solo
/// mientras suena la voz de la app; en silencio se queda quieta.
class TalkingLumi extends StatefulWidget {
  final double size;
  final MascotMood mood;
  final Color color;

  /// Al tocarla repite lo que dijo.
  final VoidCallback? onTap;

  const TalkingLumi({
    super.key,
    this.size = 96,
    this.mood = MascotMood.happy,
    this.color = AppColors.primary,
    this.onTap,
  });

  @override
  State<TalkingLumi> createState() => _TalkingLumiState();
}

class _TalkingLumiState extends State<TalkingLumi>
    with SingleTickerProviderStateMixin {
  late final AnimationController _voice = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void initState() {
    super.initState();
    AudioService.state.addListener(_sync);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  void _sync() {
    if (!mounted) return;
    final talking =
        AudioService.state.value == SpeechState.playing &&
        !MediaQuery.disableAnimationsOf(context);
    if (talking && !_voice.isAnimating) {
      _voice.repeat();
    } else if (!talking && _voice.value != 0) {
      _voice.value = 0;
    }
  }

  @override
  void dispose() {
    AudioService.state.removeListener(_sync);
    _voice.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      button: widget.onTap != null,
      label: widget.onTap == null
          ? 'Lumi, la mascota'
          : 'Lumi. Tócala para escucharla otra vez',
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedBuilder(
          animation: _voice,
          builder: (context, _) {
            final t = _voice.value * 2 * math.pi;
            // Dos ritmos sumados: la boca no se abre siempre igual.
            final mouth =
                (math.sin(t * 4).abs() * 0.65 + math.sin(t * 3).abs() * 0.35);
            return Transform.translate(
              offset: Offset(0, -math.sin(t).abs() * widget.size * 0.03),
              child: CustomPaint(
                size: Size.square(widget.size),
                painter: MascotPainter(
                  mood: widget.mood,
                  color: widget.color,
                  talk: _voice.isAnimating ? mouth : null,
                  wave: math.sin(t * 2),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Dibujo de Lumi, sin animación de entrada.
class MascotPainter extends CustomPainter {
  final MascotMood mood;
  final Color color;

  /// Apertura de la boca al hablar (0–1); null si está callada.
  final double? talk;

  /// Vaivén de la mano al hablar (-1–1).
  final double wave;

  const MascotPainter({
    required this.mood,
    required this.color,
    this.talk,
    this.wave = 0,
  });

  static const Color _ink = Color(0xFF1E2340);
  static const Color _cheek = Color(0xFFFF8FA3);
  static const Color _tongue = Color(0xFFFF7A8A);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    Offset at(double x, double y) => Offset(x * s, y * s);
    final light = Color.lerp(color, Colors.white, 0.35)!;
    final dark = Color.lerp(color, Colors.black, 0.18)!;

    // Sombra en el suelo.
    canvas.drawOval(
      Rect.fromCenter(center: at(0.5, 0.95), width: 0.5 * s, height: 0.06 * s),
      Paint()..color = Colors.black.withValues(alpha: 0.10),
    );

    // Antena con su luz.
    final antenna = Path()
      ..moveTo(0.5 * s, 0.27 * s)
      ..quadraticBezierTo(0.52 * s, 0.14 * s, 0.62 * s, 0.11 * s);
    canvas.drawPath(
      antenna,
      Paint()
        ..color = dark
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.035 * s
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      at(0.64, 0.10),
      0.085 * s,
      Paint()..color = AppColors.sunny.withValues(alpha: 0.35),
    );
    canvas.drawCircle(
      at(0.64, 0.10),
      0.055 * s,
      Paint()..color = AppColors.sunny,
    );

    // Pies.
    final foot = Paint()..color = dark;
    canvas.drawOval(
      Rect.fromCenter(
        center: at(0.38, 0.90),
        width: 0.18 * s,
        height: 0.09 * s,
      ),
      foot,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: at(0.62, 0.90),
        width: 0.18 * s,
        height: 0.09 * s,
      ),
      foot,
    );

    // Brazos (detrás del cuerpo): cápsulas giradas según el ánimo.
    void arm(Offset shoulder, double angle) {
      canvas.save();
      canvas.translate(shoulder.dx, shoulder.dy);
      canvas.rotate(angle);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(-0.05 * s, 0, 0.10 * s, 0.24 * s),
          Radius.circular(0.05 * s),
        ),
        Paint()..color = dark,
      );
      canvas.restore();
    }

    final (leftArm, restingArm) = switch (mood) {
      MascotMood.happy => (0.55, -0.55),
      MascotMood.cheer => (2.45, -2.45),
      MascotMood.think => (0.55, -2.75),
    };
    final rightArm = talk == null ? restingArm : -2.3 + wave * 0.2;
    arm(at(0.20, 0.52), leftArm);
    arm(at(0.80, 0.52), rightArm);

    // Cuerpo.
    final body = Rect.fromCenter(
      center: at(0.5, 0.58),
      width: 0.70 * s,
      height: 0.66 * s,
    );
    canvas.drawOval(
      body,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [light, color, dark],
        ).createShader(body),
    );
    // Barriga clara.
    canvas.drawOval(
      Rect.fromCenter(center: at(0.5, 0.70), width: 0.40 * s, height: 0.32 * s),
      Paint()..color = Colors.white.withValues(alpha: 0.28),
    );

    // Ojos.
    final look = switch (mood) {
      MascotMood.think => const Offset(0.018, -0.028),
      MascotMood.cheer => const Offset(0, -0.008),
      MascotMood.happy => Offset.zero,
    };
    for (final x in const [0.375, 0.625]) {
      canvas.drawCircle(at(x, 0.49), 0.105 * s, Paint()..color = Colors.white);
      final pupil = at(x + look.dx, 0.50 + look.dy);
      canvas.drawCircle(pupil, 0.058 * s, Paint()..color = _ink);
      canvas.drawCircle(
        pupil + Offset(0.02 * s, -0.022 * s),
        0.02 * s,
        Paint()..color = Colors.white,
      );
    }

    // Mejillas.
    final cheek = Paint()..color = _cheek.withValues(alpha: 0.55);
    canvas.drawCircle(at(0.27, 0.63), 0.045 * s, cheek);
    canvas.drawCircle(at(0.73, 0.63), 0.045 * s, cheek);

    // Boca.
    if (talk case final open?) {
      final mouth = Rect.fromCenter(
        center: at(0.5, 0.67),
        width: (0.19 - 0.04 * open) * s,
        height: (0.035 + 0.115 * open) * s,
      );
      canvas.drawOval(mouth, Paint()..color = _ink);
      canvas.save();
      canvas.clipPath(Path()..addOval(mouth));
      canvas.drawOval(
        mouth.translate(0, mouth.height * 0.6),
        Paint()..color = _tongue,
      );
      canvas.restore();
      return;
    }
    switch (mood) {
      case MascotMood.happy:
        canvas.drawArc(
          Rect.fromCenter(
            center: at(0.5, 0.62),
            width: 0.20 * s,
            height: 0.15 * s,
          ),
          0.15,
          math.pi - 0.30,
          false,
          Paint()
            ..color = _ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.032 * s
            ..strokeCap = StrokeCap.round,
        );
      case MascotMood.cheer:
        final mouth = Rect.fromCenter(
          center: at(0.5, 0.64),
          width: 0.22 * s,
          height: 0.20 * s,
        );
        canvas.drawArc(mouth, 0, math.pi, true, Paint()..color = _ink);
        canvas.save();
        canvas.clipPath(
          Path()
            ..addArc(mouth, 0, math.pi)
            ..close(),
        );
        canvas.drawOval(
          Rect.fromCenter(
            center: at(0.5, 0.735),
            width: 0.14 * s,
            height: 0.09 * s,
          ),
          Paint()..color = _tongue,
        );
        canvas.restore();
      case MascotMood.think:
        canvas.drawOval(
          Rect.fromCenter(
            center: at(0.52, 0.675),
            width: 0.07 * s,
            height: 0.08 * s,
          ),
          Paint()..color = _ink,
        );
    }
  }

  @override
  bool shouldRepaint(MascotPainter old) =>
      old.mood != mood ||
      old.color != color ||
      old.talk != talk ||
      old.wave != wave;
}

/// Globo de diálogo para lo que dice la mascota.
class MascotBubble extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const MascotBubble({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(
      horizontal: AppSpacing.lg,
      vertical: AppSpacing.md,
    ),
  });

  static const double _tail = 10;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return CustomPaint(
      painter: _BubblePainter(fill: colors.surface, border: colors.border),
      child: Padding(
        // El pico del globo sale por la izquierda, hacia la mascota.
        padding: const EdgeInsets.only(left: _tail).add(padding),
        child: child,
      ),
    );
  }
}

class _BubblePainter extends CustomPainter {
  final Color fill;
  final Color border;

  const _BubblePainter({required this.fill, required this.border});

  @override
  void paint(Canvas canvas, Size size) {
    const tail = MascotBubble._tail;
    final box = RRect.fromRectAndRadius(
      Rect.fromLTWH(tail, 0, size.width - tail, size.height),
      const Radius.circular(18),
    );
    final middle = size.height / 2;
    final path = Path()
      ..addRRect(box)
      ..moveTo(tail + 1, middle - 9)
      ..lineTo(0, middle)
      ..lineTo(tail + 1, middle + 9)
      ..close();
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
      path,
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    // Tapa la línea entre el pico y el cuerpo del globo.
    canvas.drawRect(
      Rect.fromLTWH(tail - 0.5, middle - 8, 2.4, 16),
      Paint()..color = fill,
    );
  }

  @override
  bool shouldRepaint(_BubblePainter old) =>
      old.fill != fill || old.border != border;
}
