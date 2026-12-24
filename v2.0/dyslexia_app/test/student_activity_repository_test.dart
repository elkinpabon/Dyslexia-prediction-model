import 'dart:convert';

import 'package:dyslexia_app/data/models/round_data.dart';
import 'package:dyslexia_app/data/services/auth/secure_session_store.dart';
import 'package:dyslexia_app/data/services/auth/student_session_client.dart';
import 'package:dyslexia_app/features/learning/services/student_activity_repository.dart';
import 'package:dyslexia_app/features/learning/screens/student_access_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _MemoryStore implements SessionTokenStore {
  String? value;

  @override
  Future<void> clear() async => value = null;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String value) async => this.value = value;
}

void main() {
  testWidgets('el acceso por código muestra solo la actividad en horizontal', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(568, 320));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final client = StudentSessionClient(
      store: _MemoryStore(),
      client: MockClient((request) async {
        expect(jsonDecode(request.body), {'code': '0007'});
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'token': 'test-student-token',
              'id': 'actividad',
              'activity': 'screening_test',
              'expected_rounds': 32,
              'elapsed_seconds': 0,
              'started': false,
              'submitted': false,
              'rounds': [],
            },
          }),
          200,
        );
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: StudentAccessScreen(
          repository: StudentActivityRepository(
            client: client,
            cache: _MemoryStore(),
          ),
        ),
      ),
    );
    final enter = find.text('Entrar');
    await tester.ensureVisible(enter);
    await tester.tap(enter);
    await tester.pumpAndSettle();
    expect(find.text('Escribe los cuatro números del código.'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), '0007');
    await tester.ensureVisible(enter);
    await tester.tap(enter);
    await tester.pumpAndSettle();
    expect(find.text('Completaste 0 de 32 rondas.'), findsOneWidget);
    expect(find.text('Historial'), findsNothing);
    expect(find.textContaining('Riesgo'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test(
    'canjea 0038, conserva el avance local y entrega con su propia sesión',
    () async {
      final auth = _MemoryStore();
      final cache = _MemoryStore();
      final paths = <String>[];
      final session = {
        'id': 'asignacion-1',
        'activity': 'screening_test',
        'started': true,
        'submitted': false,
        'expected_rounds': 32,
        'elapsed_seconds': 60,
        'rounds': <Object>[],
      };
      final client = StudentSessionClient(
        store: auth,
        client: MockClient((request) async {
          paths.add(request.url.path);
          if (request.url.path.endsWith('/access')) {
            expect(request.headers['authorization'], isNull);
            expect(jsonDecode(request.body), {'code': '0038'});
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {...session, 'token': 'test-student-token'},
              }),
              200,
            );
          }
          expect(
            request.headers['authorization'],
            'Student test-student-token',
          );
          if (request.url.path.endsWith('/submit')) {
            expect((jsonDecode(request.body)['rounds'] as List).length, 32);
            return http.Response(
              '{"success":true,"data":{"submitted":true}}',
              200,
            );
          }
          return http.Response(
            jsonEncode({'success': true, 'data': session}),
            200,
          );
        }),
      );
      final repository = StudentActivityRepository(
        client: client,
        cache: cache,
      );
      final activity = await repository.redeem('0038');
      final local = activity.withProgress([
        for (var ordinal = 1; ordinal <= 32; ordinal++)
          RoundData.calculate(
            roundNumber: ordinal,
            taskNumber: 33 - ordinal,
            clicks: 2,
            hits: 1,
            misses: 1,
          ),
      ], 150);
      await repository.save(local);

      final restored = await repository.restore();
      expect(restored.rounds.length, 32);
      expect(restored.rounds.first.taskNumber, 32);
      expect(restored.elapsedSeconds, 150);
      await repository.submit(restored);
      expect(paths, [
        '/api/student/access',
        '/api/student/session',
        '/api/student/submit',
      ]);
      await repository.clear();
      expect(auth.value, isNull);
      expect(cache.value, isNull);
    },
  );
}
