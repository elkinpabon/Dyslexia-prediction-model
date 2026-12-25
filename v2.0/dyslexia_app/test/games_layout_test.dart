import 'package:dyslexia_app/core/theme/app_theme.dart';
import 'package:dyslexia_app/data/models/round_data.dart';
import 'package:dyslexia_app/data/services/audio/audio_service.dart';
import 'package:dyslexia_app/features/activities/dictation/text_rounds_screen.dart';
import 'package:dyslexia_app/features/activities/dictation/widgets/dictation_result_card.dart';
import 'package:dyslexia_app/features/activities/dictation/widgets/listen_again_button.dart';
import 'package:dyslexia_app/features/activities/memory/memory_rounds_screen.dart';
import 'package:dyslexia_app/features/activities/memory/widgets/memory_element_grid.dart';
import 'package:dyslexia_app/features/activities/memory/widgets/memory_slot_row.dart';
import 'package:dyslexia_app/features/activities/shared/activity_progress_scope.dart';
import 'package:dyslexia_app/features/activities/sound_letter/sequence_rounds_screen.dart';
import 'package:dyslexia_app/features/activities/sound_letter/widgets/listen_panel.dart';
import 'package:dyslexia_app/features/activities/sound_letter/widgets/selection_result_banner.dart';
import 'package:dyslexia_app/features/activities/spelling/speed_rounds_screen.dart';
import 'package:dyslexia_app/features/activities/spelling/widgets/round_result_card.dart';
import 'package:dyslexia_app/features/activities/spelling/widgets/sentence_board.dart';
import 'package:dyslexia_app/features/activities/visual_discrimination/visual_discrimination_screen.dart';
import 'package:dyslexia_app/features/activities/visual_discrimination/widgets/target_letter_panel.dart';
import 'package:dyslexia_app/shared/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Voz muda: las pantallas avanzan sin red ni altavoz.
class _SilentAudio implements AudioService {
  @override
  Future<void> initializeTts() async {}
  @override
  Future<void> prepare(String text, {double? rate}) async {}
  @override
  Future<bool> speak(
    String text, {
    double? rate,
    double? pitch,
    Object? owner,
  }) async => true;
  @override
  Future<void> speakWithPause(
    String text, {
    double? rate,
    double? pitch,
    Duration pause = const Duration(milliseconds: 800),
    Object? owner,
  }) async {}
  @override
  Future<void> stopSpeaking({Object? owner}) async {}
  @override
  void dispose() {}
}

/// Lado mínimo, en dp, que debe conservar cada opción para poder tocarla.
const _minTouch = 44.0;

/// Lo que el niño necesita ver entero para jugar una ronda.
const _visibleTypes = <Type>[
  OptionTile,
  AppButton,
  ListenAgainButton,
  TextField,
  TargetLetterPanel,
  ListenPanel,
  SentenceBoard,
  MemorySlotRow,
  SelectionResultBanner,
  RoundResultCard,
  DictationResultCard,
];

/// Cada juego de práctica se ve completo, sin deslizar, también en un
/// celular: la app solo funciona en horizontal y ahí el alto es muy poco.
void main() {
  setUp(() => AudioService.debugOverride = _SilentAudio());
  tearDown(() => AudioService.debugOverride = null);

  const screens = {
    'celular pequeño (640×360)': Size(640, 360),
    'celular (891×411)': Size(891, 411),
    'tablet (1280×800)': Size(1280, 800),
  };

  Future<void> wait(WidgetTester tester, int milliseconds) async {
    for (var elapsed = 0; elapsed < milliseconds; elapsed += 100) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    for (var tries = 0; tries < 300 && finder.evaluate().isEmpty; tries++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(finder, findsWidgets);
    await wait(tester, 700);
  }

  /// Rondas ya jugadas, para abrir el juego en una ronda avanzada.
  List<RoundData> played(int count) => [
    for (var round = 1; round <= count; round++)
      RoundData.calculate(
        roundNumber: round,
        taskNumber: round,
        clicks: 1,
        hits: 1,
        misses: 0,
      ),
  ];

  Future<List<String>> play(
    WidgetTester tester,
    Size size,
    Widget game, {
    int roundsDone = 0,
    required Future<void> Function(void Function(String when) check) rounds,
  }) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    final screen = Offset.zero & size;
    final problems = <String>[];

    void check(String when) {
      final error = tester.takeException();
      if (error != null) problems.add('$when: $error');
      for (final type in _visibleTypes) {
        for (final element in find.byType(type).evaluate()) {
          final box = element.renderObject! as RenderBox;
          final rect = MatrixUtils.transformRect(
            box.getTransformTo(null),
            Offset.zero & box.size,
          );
          if (rect.left < -0.5 ||
              rect.top < -0.5 ||
              rect.right > screen.right + 0.5 ||
              rect.bottom > screen.bottom + 0.5) {
            problems.add('$when: $type fuera de pantalla $rect');
          }
          if (type == OptionTile && rect.shortestSide < _minTouch - 0.01) {
            problems.add(
              '$when: opción de ${rect.shortestSide.toStringAsFixed(1)} dp',
            );
          }
        }
      }
      for (final scrollable in tester.stateList<ScrollableState>(
        find.byType(Scrollable),
      )) {
        final extent = scrollable.position.maxScrollExtent;
        if (extent > 1) {
          problems.add('$when: hay que deslizar ${extent.round()} dp');
        }
      }
    }

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ActivityProgressScope(
          attemptId: 'intento',
          rounds: played(roundsDone),
          elapsedSeconds: 0,
          isResuming: roundsDone > 0,
          onProgress: (_, __) {},
          onFinish: (_) {},
          child: game,
        ),
      ),
    );
    final start = find.text(roundsDone > 0 ? 'Continuar' : 'A jugar');
    await waitFor(tester, start);
    check('instrucciones');
    await tester.tap(start);
    await wait(tester, 1200);
    await rounds(check);

    // Deja terminar los temporizadores de la ronda antes de cerrar.
    await tester.pumpWidget(const SizedBox());
    await wait(tester, 6000);
    return problems;
  }

  for (final MapEntry(key: name, value: size) in screens.entries) {
    testWidgets('Discriminación Visual cabe completa en $name', (tester) async {
      // La ronda 9 usa la cuadrícula más grande: 36 letras.
      final problems = await play(
        tester,
        size,
        const VisualDiscriminationActivityScreen(
          userId: 'tutor',
          childId: 'perfil',
        ),
        roundsDone: 8,
        rounds: (check) async {
          await waitFor(tester, find.byType(OptionTile));
          expect(find.byType(OptionTile), findsNWidgets(36));
          check('ronda 9');
          await tester.tap(find.byType(OptionTile).first);
          await wait(tester, 400);
          check('ronda 9 tras tocar');
        },
      );
      expect(problems, isEmpty, reason: problems.join('\n'));
    });

    testWidgets('Sonido-Letra cabe completo en $name', (tester) async {
      final problems = await play(
        tester,
        size,
        const SequenceRoundsActivityScreen(userId: 'tutor', childId: 'perfil'),
        rounds: (check) async {
          await waitFor(tester, find.byType(OptionTile));
          check('ronda 1');
          await tester.tap(find.byType(OptionTile).first);
          await waitFor(tester, find.byType(SelectionResultBanner));
          check('ronda 1 con resultado');
        },
      );
      expect(problems, isEmpty, reason: problems.join('\n'));
    });

    testWidgets('Errores Ortográficos cabe completo en $name', (tester) async {
      final problems = await play(
        tester,
        size,
        const SpeedRoundsActivityScreen(userId: 'tutor', childId: 'perfil'),
        rounds: (check) async {
          await waitFor(tester, find.byType(OptionTile));
          check('ronda 1');
          await tester.tap(find.byType(OptionTile).first);
          await wait(tester, 300);
          await tester.tap(find.text('Enviar respuesta'));
          await waitFor(tester, find.byType(RoundResultCard));
          check('ronda 1 con resultado');
        },
      );
      expect(problems, isEmpty, reason: problems.join('\n'));
    });

    testWidgets('Memoria Secuencial cabe completa en $name', (tester) async {
      // La ronda 10 pide la secuencia más larga: 8 casillas.
      final problems = await play(
        tester,
        size,
        const MemoryRoundsActivityScreen(userId: 'tutor', childId: 'perfil'),
        roundsDone: 9,
        rounds: (check) async {
          check('memorizar');
          await waitFor(tester, find.byType(MemoryElementGrid));
          expect(find.byType(OptionTile), findsNWidgets(16));
          check('ronda 10');
          for (var tap = 0; tap < 4; tap++) {
            await tester.tap(find.byType(OptionTile).at(tap));
            await wait(tester, 200);
          }
          check('ronda 10 respondiendo');
        },
      );
      expect(problems, isEmpty, reason: problems.join('\n'));
    });

    testWidgets('Dictado Auditivo cabe completo en $name', (tester) async {
      final problems = await play(
        tester,
        size,
        const TextRoundsActivityScreen(userId: 'tutor', childId: 'perfil'),
        rounds: (check) async {
          await waitFor(tester, find.byType(TextField));
          check('ronda 1');
          await tester.enterText(find.byType(TextField), 'casa');
          await wait(tester, 300);
          await tester.tap(find.text('Enviar'));
          await waitFor(tester, find.byType(DictationResultCard));
          check('ronda 1 con resultado');
        },
      );
      expect(problems, isEmpty, reason: problems.join('\n'));
    });
  }

  // El teclado sin sugerencias de Android deja libres unos 110 dp de alto.
  for (final size in const [Size(640, 360), Size(891, 411)]) {
    testWidgets('Dictado Auditivo se puede escribir con el teclado abierto en '
        '${size.width.round()}×${size.height.round()}', (tester) async {
      const freeHeight = 110.0;
      final problems = await play(
        tester,
        size,
        const TextRoundsActivityScreen(userId: 'tutor', childId: 'perfil'),
        rounds: (check) async {
          await waitFor(tester, find.byType(TextField));
          await tester.showKeyboard(find.byType(TextField));
          tester.view.viewInsets = FakeViewPadding(
            bottom: size.height - freeHeight,
          );
          await wait(tester, 600);
          // Palabra corta: la fuente de las pruebas es más ancha que Lexend.
          await tester.enterText(find.byType(TextField), 'casa');
          await wait(tester, 300);
          check('escribiendo');

          // Lo que escribe, escuchar de nuevo y enviar quedan sobre el
          // teclado; la barra de la ronda cede su sitio.
          for (final type in [TextField, ListenAgainButton, AppButton]) {
            expect(find.byType(type), findsOneWidget, reason: '$type');
            expect(
              tester.getRect(find.byType(type)).bottom,
              lessThanOrEqualTo(freeHeight),
              reason: '$type queda tapado por el teclado',
            );
          }
          expect(find.text('casa'), findsOneWidget);
          expect(find.text('Ronda 1/10'), findsNothing);
          expect(
            tester.testTextInput.hasAnyClients,
            isTrue,
            reason: 'el campo perdió el foco al cambiar la disposición',
          );

          await tester.tap(find.text('Enviar'));
          tester.view.resetViewInsets();
          await waitFor(tester, find.byType(DictationResultCard));
          expect(find.text('Ronda 1/10'), findsOneWidget);
          check('ronda 1 con resultado');
        },
      );
      expect(problems, isEmpty, reason: problems.join('\n'));
    });
  }
}
