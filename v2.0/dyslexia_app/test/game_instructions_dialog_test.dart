import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dyslexia_app/core/theme/app_theme.dart';
import 'package:dyslexia_app/data/services/audio/audio_service.dart';
import 'package:dyslexia_app/features/activities/shared/game_instructions_dialog.dart';
import 'package:dyslexia_app/shared/widgets/game/answer_feedback_overlay.dart';

class _Audio implements AudioService {
  final spoken = <String>[];
  int stops = 0;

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
  }) async {
    spoken.add(text);
    return true;
  }

  @override
  Future<void> speakWithPause(
    String text, {
    double? rate,
    double? pitch,
    Duration pause = const Duration(milliseconds: 800),
    Object? owner,
  }) => speak(text);
  @override
  Future<void> stopSpeaking({Object? owner}) async {
    stops++;
  }

  @override
  void dispose() {}
}

const instructions =
    'Observa las letras y toca las que son iguales al modelo. Cuando estés listo, pulsa A jugar.';

void main() {
  testWidgets('muestra y lee la explicación, pero espera a A jugar', (
    tester,
  ) async {
    final audio = _Audio();
    bool? decision;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  decision = await GameInstructionsDialog.show(
                    context,
                    title: 'Discriminación Visual',
                    instructions: instructions,
                    icon: Icons.visibility_rounded,
                    accent: AppColors.activityVisual,
                    audio: audio,
                  ),
              child: const Text('Abrir juego'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir juego'));
    await tester.pumpAndSettle();
    expect(find.text(instructions), findsOneWidget);
    expect(audio.spoken, [instructions]);
    await tester.pump(const Duration(seconds: 10));
    expect(
      decision,
      isNull,
      reason: 'Terminar la voz no debe comenzar el juego',
    );
    await tester.ensureVisible(find.text('Escuchar'));
    await tester.tap(find.text('Escuchar'));
    await tester.pumpAndSettle();
    expect(audio.spoken, [instructions, instructions]);
    await tester.ensureVisible(find.text('A jugar'));
    await tester.tap(find.text('A jugar'));
    await tester.pumpAndSettle();
    expect(decision, isTrue);
    expect(audio.stops, greaterThanOrEqualTo(1));
    expect(find.text(instructions), findsNothing);
  });

  testWidgets('permite volver al menú sin comenzar', (tester) async {
    final audio = _Audio();
    bool? decision;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  decision = await GameInstructionsDialog.show(
                    context,
                    title: 'Memoria',
                    instructions: instructions,
                    icon: Icons.memory_rounded,
                    accent: AppColors.activityMemory,
                    audio: audio,
                  ),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Volver al menú'));
    await tester.pumpAndSettle();
    expect(decision, isFalse);
    expect(audio.stops, greaterThanOrEqualTo(1));
  });

  testWidgets('el panel se adapta a landscape compacto y texto ampliado', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(640, 360));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.3)),
          child: child!,
        ),
        home: Scaffold(
          body: GameInstructionsDialog(
            title: 'Correspondencia Sonido-Letra',
            instructions: instructions,
            icon: Icons.hearing_rounded,
            accent: AppColors.activitySoundLetter,
            audio: _Audio(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('A jugar'));
    expect(tester.takeException(), isNull);
    expect(find.text('A jugar'), findsOneWidget);
  });

  testWidgets('el cribado usa el mismo icono neutro para cualquier respuesta', (
    tester,
  ) async {
    for (final correct in [true, false]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AnswerFeedbackOverlay(
              show: true,
              correct: correct,
              neutral: true,
            ),
          ),
        ),
      );
      expect(find.byIcon(Icons.touch_app_rounded), findsOneWidget);
      expect(find.byIcon(Icons.check_rounded), findsNothing);
      expect(find.byIcon(Icons.close_rounded), findsNothing);
    }
  });
}
