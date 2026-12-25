import 'package:dyslexia_app/core/theme/app_theme.dart';
import 'package:dyslexia_app/data/services/audio/sound_effects.dart';
import 'package:dyslexia_app/data/services/audio/sound_settings.dart';
import 'package:dyslexia_app/features/settings/widgets/sound_volume_card.dart';
import 'package:dyslexia_app/features/results/widgets/celebration_header.dart';
import 'package:dyslexia_app/shared/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingSfx implements SfxDriver {
  final played = <Sfx>[];
  final volumes = <double>[];

  @override
  Future<void> preload() async {}

  @override
  Future<void> play(Sfx sound, double volume) async {
    played.add(sound);
    volumes.add(volume);
  }
}

Widget _app(Widget child, {ThemeData? theme}) => MaterialApp(
  theme: theme ?? AppTheme.light,
  home: Scaffold(body: Center(child: child)),
);

void main() {
  late _RecordingSfx sfx;

  setUp(() {
    sfx = _RecordingSfx();
    SoundEffects.debugOverride = sfx;
    SharedPreferences.setMockInitialValues({});
    SoundSettings.instance.preview(SoundSettings.defaultVolume);
  });

  tearDown(() {
    SoundEffects.debugOverride = null;
    SoundSettings.instance.preview(SoundSettings.defaultVolume);
  });

  group('Piezas visuales para niños', () {
    testWidgets('la mascota se dibuja en todos sus ánimos y temas', (
      tester,
    ) async {
      for (final theme in [AppTheme.light, AppTheme.dark]) {
        for (final mood in MascotMood.values) {
          await tester.pumpWidget(
            _app(KidsMascot(mood: mood, size: 48), theme: theme),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '$mood');
          expect(find.bySemanticsLabel('Lumi, la mascota'), findsOneWidget);
        }
      }
    });

    testWidgets('el globo de la mascota se ajusta a su texto', (tester) async {
      await tester.pumpWidget(
        _app(
          const SizedBox(
            width: 240,
            child: Row(
              children: [
                KidsMascot(size: 64),
                Expanded(
                  child: MascotBubble(
                    child: Text('Toca las letras iguales al modelo.'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('fondo y confeti no interceptan los toques', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Stack(
              children: [
                const Positioned.fill(child: KidsBackdrop()),
                Center(
                  child: AppButton(label: 'Jugar', onPressed: () => taps++),
                ),
                const Positioned.fill(child: ConfettiBurst()),
              ],
            ),
          ),
        ),
      );
      // A mitad de la lluvia de confeti el botón sigue respondiendo.
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tap(find.text('Jugar'));
      expect(taps, 1);
      // El confeti cae una sola vez: no deja animaciones en bucle.
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    test('las estrellas premian sin castigar: terminar da al menos una', () {
      expect(StarRating.forAccuracy(0), 1);
      expect(StarRating.forAccuracy(0.59), 1);
      expect(StarRating.forAccuracy(0.6), 2);
      expect(StarRating.forAccuracy(0.84), 2);
      expect(StarRating.forAccuracy(0.85), 3);
      expect(StarRating.forAccuracy(1), 3);
    });

    testWidgets('las estrellas se leen como «2 de 3 estrellas»', (
      tester,
    ) async {
      await tester.pumpWidget(_app(const StarRating(stars: 2)));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('2 de 3 estrellas'), findsOneWidget);
      expect(find.byIcon(Icons.star_rounded), findsNWidgets(3));
    });

    testWidgets('la mascota celebra los juegos pero no el cribado', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const CelebrationHeader(activityName: 'Dictado', roundsCompleted: 10),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(KidsMascot), findsOneWidget);

      await tester.pumpWidget(
        _app(
          const CelebrationHeader(
            activityName: 'Prueba de cribado',
            roundsCompleted: 32,
            celebrate: false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(KidsMascot), findsNothing);
    });
  });

  group('Respuesta al niño en los juegos', () {
    Future<void> show(
      WidgetTester tester, {
      required bool correct,
      bool neutral = false,
    }) async {
      await tester.pumpWidget(
        _app(AnswerFeedbackOverlay(show: false, neutral: neutral)),
      );
      await tester.pumpWidget(
        _app(
          AnswerFeedbackOverlay(show: true, correct: correct, neutral: neutral),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('acertar muestra una estrella, «¡Muy bien!» y su sonido', (
      tester,
    ) async {
      await show(tester, correct: true);
      expect(find.text('¡Muy bien!'), findsOneWidget);
      expect(find.byIcon(Icons.star_rounded), findsOneWidget);
      expect(sfx.played, [Sfx.success]);
    });

    testWidgets('fallar anima con «¡Casi!» y un sonido suave', (tester) async {
      await show(tester, correct: false);
      expect(find.text('¡Casi!'), findsOneWidget);
      expect(sfx.played, [Sfx.oops]);
    });

    testWidgets('en el cribado no hay texto ni sonido de acierto o fallo', (
      tester,
    ) async {
      for (final correct in [true, false]) {
        await show(tester, correct: correct, neutral: true);
        expect(find.text('¡Muy bien!'), findsNothing);
        expect(find.text('¡Casi!'), findsNothing);
        expect(find.byIcon(Icons.touch_app_rounded), findsOneWidget);
      }
      expect(sfx.played, isEmpty);
    });
  });

  group('Sonido al tocar', () {
    testWidgets('una opción suena igual sea cual sea la respuesta', (
      tester,
    ) async {
      final chosen = <String>[];
      await tester.pumpWidget(
        _app(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final letter in ['b', 'd'])
                OptionTile(
                  text: letter,
                  width: 80,
                  height: 80,
                  onTap: () => chosen.add(letter),
                ),
            ],
          ),
        ),
      );
      await tester.tap(find.text('b'));
      await tester.tap(find.text('d'));
      await tester.pumpAndSettle();
      expect(chosen, ['b', 'd']);
      expect(sfx.played, [Sfx.tap, Sfx.tap]);
    });

    testWidgets('lo que está desactivado no suena', (tester) async {
      await tester.pumpWidget(
        _app(const AppButton(label: 'Enviar', onPressed: null)),
      );
      await tester.tap(find.text('Enviar'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(sfx.played, isEmpty);
    });

    testWidgets('un fallo del audio no rompe el toque', (tester) async {
      SoundEffects.debugOverride = _BrokenSfx();
      var taps = 0;
      await tester.pumpWidget(
        _app(AppButton(label: 'Jugar', onPressed: () => taps++)),
      );
      await tester.tap(find.text('Jugar'));
      await tester.pumpAndSettle();
      expect(taps, 1);
      expect(tester.takeException(), isNull);
    });
  });

  group('Volumen de los sonidos', () {
    test('va de silencio a máximo en pasos de 10', () {
      final sound = SoundSettings();
      expect(sound.percent, 70);
      sound.preview(0.44);
      expect(sound.percent, 40);
      sound.preview(7);
      expect(sound.percent, 100);
      sound.preview(-1);
      expect(sound.isMuted, isTrue);
    });

    test('silenciar y volver recupera el volumen anterior', () async {
      final sound = SoundSettings();
      await sound.setVolume(0.4);
      await sound.toggleMute();
      expect(sound.isMuted, isTrue);
      await sound.toggleMute();
      expect(sound.percent, 40);
    });

    test('el volumen elegido se conserva al volver a abrir la app', () async {
      await SoundSettings().setVolume(0.2);
      final reopened = SoundSettings();
      await reopened.load();
      expect(reopened.percent, 20);

      await reopened.setVolume(0);
      final silent = SoundSettings();
      await silent.load();
      expect(silent.isMuted, isTrue);
    });

    testWidgets('en silencio no suena nada; al bajar, suena más bajo', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(AppButton(label: 'Jugar', onPressed: () {})),
      );

      SoundSettings.instance.preview(0);
      await tester.tap(find.text('Jugar'));
      await tester.pumpAndSettle();
      expect(sfx.played, isEmpty);

      SoundSettings.instance.preview(0.5);
      await tester.tap(find.text('Jugar'));
      SoundSettings.instance.preview(1);
      await tester.tap(find.text('Jugar'));
      await tester.pumpAndSettle();
      expect(sfx.played, [Sfx.tap, Sfx.tap]);
      expect(sfx.volumes.first, closeTo(Sfx.tap.volume * 0.5, 1e-9));
      expect(sfx.volumes.last, closeTo(Sfx.tap.volume, 1e-9));
    });

    testWidgets('el selector de Configuración sube, baja y silencia', (
      tester,
    ) async {
      final sound = SoundSettings();
      await tester.pumpWidget(
        _app(SizedBox(width: 520, child: SoundVolumeCard(settings: sound))),
      );
      expect(find.text('70 %'), findsOneWidget);

      await tester.tap(find.byTooltip('Silenciar sonidos'));
      await tester.pumpAndSettle();
      expect(sound.isMuted, isTrue);
      expect(find.text('Silencio'), findsOneWidget);
      expect(find.byTooltip('Activar sonidos'), findsOneWidget);

      await tester.tap(find.byTooltip('Activar sonidos'));
      await tester.pumpAndSettle();
      expect(find.text('70 %'), findsOneWidget);

      // Arrastrar hasta el extremo derecho sube al máximo y hasta el
      // izquierdo silencia.
      await tester.drag(find.byType(Slider), const Offset(600, 0));
      await tester.pumpAndSettle();
      expect(sound.percent, 100);
      await tester.drag(find.byType(Slider), const Offset(-600, 0));
      await tester.pumpAndSettle();
      expect(sound.isMuted, isTrue);
      expect(tester.takeException(), isNull);
    });
  });
}

class _BrokenSfx implements SfxDriver {
  @override
  Future<void> preload() async {}

  @override
  Future<void> play(Sfx sound, double volume) => throw StateError('sin audio');
}
