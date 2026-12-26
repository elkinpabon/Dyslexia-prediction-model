import 'dart:convert';

import 'package:dyslexia_app/core/theme/app_theme.dart';
import 'package:dyslexia_app/data/models/round_data.dart';
import 'package:dyslexia_app/data/services/audio/audio_service.dart';
import 'package:dyslexia_app/data/services/auth/secure_session_store.dart';
import 'package:dyslexia_app/data/services/auth/student_session_client.dart';
import 'package:dyslexia_app/data/services/db/practice_progress_service.dart';
import 'package:dyslexia_app/features/games/practice_game.dart';
import 'package:dyslexia_app/features/games/screens/games_menu_screen.dart';
import 'package:dyslexia_app/features/games/widgets/recent_activities.dart';
import 'package:dyslexia_app/features/learning/screens/student_access_screen.dart';
import 'package:dyslexia_app/features/learning/services/student_activity_repository.dart';
import 'package:dyslexia_app/shared/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemoryStore implements SessionTokenStore {
  String? value;

  @override
  Future<void> clear() async => value = null;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String value) async => this.value = value;
}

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

/// Cada juego de práctica se retoma desde «Actividades recientes» en la ronda
/// siguiente a la última guardada, y un juego no arrastra el avance de otro.
void main() {
  setUp(() => AudioService.debugOverride = _SilentAudio());
  tearDown(() => AudioService.debugOverride = null);

  Future<void> wait(WidgetTester tester, int milliseconds) async {
    for (var elapsed = 0; elapsed < milliseconds; elapsed += 100) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  List<RoundData> played(int count) => [
    for (var round = 1; round <= count; round++)
      RoundData.calculate(
        roundNumber: round,
        taskNumber: round,
        clicks: 2,
        hits: 1,
        misses: 1,
      ),
  ];

  for (final game in PracticeGame.values) {
    testWidgets('${game.title} se retoma donde quedó', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1280, 800);
      addTearDown(tester.view.reset);
      const saved = 4;
      const service = PracticeProgressService();
      await service.save(
        'tutor',
        'perfil',
        PracticeProgress(
          attemptId: 'intento-${game.id}',
          activityId: game.id,
          rounds: played(saved),
          elapsedSeconds: 75,
          savedAt: DateTime.now(),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const GamesMenuScreen(userId: 'tutor', childId: 'perfil'),
        ),
      );
      await wait(tester, 800);

      // Solo este juego aparece como partida guardada.
      expect(
        find.text('Práctica lúdica · $saved de 10 rondas'),
        findsOneWidget,
      );
      final resume = find.descendant(
        of: find.byType(RecentActivities),
        matching: find.text('Continuar'),
      );
      expect(resume, findsOneWidget);
      await tester.ensureVisible(resume);
      await wait(tester, 300);
      await tester.tap(resume);
      await wait(tester, 1000);

      expect(find.text('Retoma tu práctica'), findsOneWidget);
      await tester.tap(find.widgetWithText(AppButton, 'Continuar'));
      // La memoria muestra antes la secuencia; el resto abre la ronda ya.
      for (
        var tries = 0;
        tries < 100 && find.text('Ronda ${saved + 1}/10').evaluate().isEmpty;
        tries++
      ) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('Ronda ${saved + 1}/10'), findsOneWidget);
      // El cronómetro sigue desde el tiempo guardado, no desde cero.
      expect(find.textContaining('01:1'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Salir conserva el avance: sigue en la ronda guardada.
      await tester.pumpWidget(const SizedBox());
      await wait(tester, 6000);
      final kept = await service.listFor('tutor', 'perfil');
      expect(kept.single.rounds.length, saved);
      expect(kept.single.attemptId, 'intento-${game.id}');
    });
  }

  test('El avance de un perfil no aparece en otro', () async {
    SharedPreferences.setMockInitialValues({});
    const service = PracticeProgressService();
    await service.save(
      'tutor',
      'ana',
      PracticeProgress(
        attemptId: 'intento-ana',
        activityId: PracticeGame.memory.id,
        rounds: played(3),
        elapsedSeconds: 40,
        savedAt: DateTime.now(),
      ),
    );
    expect(await service.listFor('tutor', 'luis'), isEmpty);
    expect(await service.listFor('otro', 'ana'), isEmpty);
    expect((await service.listFor('tutor', 'ana')).single.rounds.length, 3);
  });

  /// Abre el acceso de estudiante con una actividad asignada que el servidor
  /// ya tiene a medias y devuelve las peticiones que hace la app.
  Future<List<String>> openAssigned(
    WidgetTester tester, {
    required String activity,
    required int done,
    required int total,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 800);
    addTearDown(tester.view.reset);
    final requests = <String>[];
    final client = StudentSessionClient(
      store: _MemoryStore(),
      client: MockClient((request) async {
        requests.add('${request.method} ${request.url.path.split('/').last}');
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'token': 'sesion-de-estudiante-para-la-prueba',
              'id': 'asignada',
              'activity': activity,
              'expected_rounds': total,
              'elapsed_seconds': 90,
              'started': true,
              'submitted': false,
              'rounds': [
                for (var round = 1; round <= done; round++)
                  {
                    'round_number': round,
                    'task_number': round,
                    'clicks': 2,
                    'hits': 1,
                    'misses': 1,
                    'score': 1,
                  },
              ],
            },
          }),
          200,
        );
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: StudentAccessScreen(
          initialCode: '0038',
          repository: StudentActivityRepository(
            client: client,
            cache: _MemoryStore(),
          ),
        ),
      ),
    );
    await wait(tester, 1500);
    return requests;
  }

  for (final game in PracticeGame.values) {
    testWidgets('${game.title} asignado se retoma con un código nuevo', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      const done = 6;
      final requests = await openAssigned(
        tester,
        activity: game.id,
        done: done,
        total: 10,
      );
      expect(requests, ['POST access']);
      expect(find.text(game.title), findsOneWidget);
      expect(
        find.text('Llevas $done de 10 rondas. Sigues en la ronda ${done + 1}.'),
        findsOneWidget,
      );

      await tester.tap(find.widgetWithText(AppButton, 'Continuar actividad'));
      await wait(tester, 1500);
      expect(requests, ['POST access', 'POST start']);
      expect(find.text('Retoma tu práctica'), findsOneWidget);
      await tester.tap(find.widgetWithText(AppButton, 'Continuar'));
      for (
        var tries = 0;
        tries < 100 && find.text('Ronda ${done + 1}/10').evaluate().isEmpty;
        tries++
      ) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('Ronda ${done + 1}/10'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await wait(tester, 6000);
    });
  }

  testWidgets('La prueba de cribado asignada sigue en la tarea pendiente', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    const done = 10;
    final requests = await openAssigned(
      tester,
      activity: 'screening_test',
      done: done,
      total: 32,
    );
    expect(find.text('Prueba de cribado'), findsOneWidget);
    expect(
      find.text('Llevas $done de 32 tareas. Sigues en la tarea ${done + 1}.'),
      findsOneWidget,
    );

    await tester.tap(find.widgetWithText(AppButton, 'Continuar actividad'));
    for (
      var tries = 0;
      tries < 100 && find.textContaining('Tarea ${done + 1} de 32').evaluate().isEmpty;
      tries++
    ) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(requests, ['POST access', 'POST start']);
    expect(find.textContaining('Tarea ${done + 1} de 32'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await wait(tester, 6000);
  });
}
