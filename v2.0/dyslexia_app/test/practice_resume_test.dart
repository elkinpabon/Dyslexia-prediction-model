import 'package:dyslexia_app/data/services/audio/audio_service.dart';
import 'package:dyslexia_app/data/services/db/practice_progress_service.dart';
import 'package:dyslexia_app/features/games/screens/games_menu_screen.dart';
import 'package:dyslexia_app/features/games/widgets/recent_activities.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// El entorno de pruebas no tiene reproductor de audio.
class _SilentAudio implements AudioService {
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
  Future<void> stopSpeaking({Object? owner}) async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(() => AudioService.debugOverride = _SilentAudio());
  tearDown(() => AudioService.debugOverride = null);

  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Cerrar un intento no elimina un avance posterior del mismo juego',
    () async {
      SharedPreferences.setMockInitialValues({});
      const service = PracticeProgressService();
      await service.save(
        'tutor',
        'perfil',
        PracticeProgress(
          attemptId: 'actual',
          activityId: 'audio_dictation',
          rounds: const [],
          elapsedSeconds: 0,
          savedAt: DateTime.now(),
        ),
      );
      await service.finish('tutor', 'perfil', 'audio_dictation', 'anterior');
      expect(
        (await service.listFor('tutor', 'perfil')).single.attemptId,
        'actual',
      );
      await service.finish('tutor', 'perfil', 'audio_dictation', 'actual');
      expect(await service.listFor('tutor', 'perfil'), isEmpty);
    },
  );

  testWidgets(
    'Guarda al salir y continúa el dictado desde Actividades recientes',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.binding.setSurfaceSize(const Size(720, 420));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const menu = MaterialApp(
        home: GamesMenuScreen(userId: 'tutor', childId: 'perfil'),
      );
      await tester.pumpWidget(menu);
      await tester.pumpAndSettle();

      final dictation = find.text('Dictado Auditivo');
      await tester.scrollUntilVisible(dictation.hitTestable(), 120);
      await tester.tap(dictation);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pump(const Duration(milliseconds: 450));
      final start = find.text('A jugar');
      await tester.ensureVisible(start);
      await tester.tap(start);
      await tester.pumpAndSettle();

      expect(find.text('Ronda 1/10'), findsOneWidget);
      final skip = find.text('Saltar');
      await tester.ensureVisible(skip);
      await tester.pumpAndSettle();
      await tester.tap(skip);
      await tester.pumpAndSettle();
      expect(find.text('Ronda 2/10'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();

      const service = PracticeProgressService();
      final saved = await service.listFor('tutor', 'perfil');
      expect(saved.single.rounds.single.roundNumber, 1);
      expect(await service.listFor('tutor', 'otro'), isEmpty);
      expect(await service.listFor('otro', 'perfil'), isEmpty);

      // Recrear el menú verifica que la navegación no depende del widget previo.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(menu);
      await tester.pumpAndSettle();
      final resume = find.descendant(
        of: find.byType(RecentActivities),
        matching: find.text('Continuar'),
      );
      await tester.scrollUntilVisible(resume.hitTestable(), 100);
      expect(find.text('Práctica lúdica · 1 de 10 rondas'), findsOneWidget);
      await tester.tap(resume);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pump(const Duration(milliseconds: 450));

      final resumeGame = find.text('Continuar');
      await tester.ensureVisible(resumeGame);
      await tester.tap(resumeGame);
      await tester.pumpAndSettle();
      expect(find.text('Ronda 2/10'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
