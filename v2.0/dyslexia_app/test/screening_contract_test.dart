import 'package:flutter_test/flutter_test.dart';

import 'package:dyslexia_app/data/models/activity_result.dart';
import 'package:dyslexia_app/data/models/child_profile.dart';
import 'package:dyslexia_app/data/models/round_data.dart';
import 'package:dyslexia_app/features/screening/models/screening_phase.dart';
import 'package:dyslexia_app/features/screening/models/screening_task_bank.dart';

void main() {
  group('Contrato de fases del cribado', () {
    test('el total es exactamente 32 (máximo de rondas del modelo ML)', () {
      expect(ScreeningPhases.totalTasks, 32);
    });

    test('las fases son contiguas, sin huecos ni solapamientos', () {
      var expectedStart = 0;
      for (final config in ScreeningPhases.all) {
        expect(config.firstTask, expectedStart,
            reason: 'La fase ${config.phase} debería empezar en '
                '$expectedStart y empieza en ${config.firstTask}');
        expect(config.taskCount, greaterThan(0));
        expectedStart += config.taskCount;
      }
      expect(expectedStart, ScreeningPhases.totalTasks,
          reason: 'La suma de tareas por fase debe ser el total del test');
    });

    test('las 7 fases del cribado están presentes', () {
      final phases = ScreeningPhases.all.map((c) => c.phase).toSet();
      expect(phases, ScreeningPhase.values.toSet());
    });

    test('forTask resuelve la fase correcta para cada tarea', () {
      for (final config in ScreeningPhases.all) {
        for (var i = 0; i < config.taskCount; i++) {
          expect(ScreeningPhases.forTask(config.firstTask + i).phase,
              config.phase);
        }
      }
    });

    test('la fase de memoria tiene una longitud de secuencia por tarea', () {
      final memory = ScreeningPhases.of(ScreeningPhase.memory);
      expect(
        ScreeningTaskBank.memorySequenceLengths.length,
        memory.taskCount,
      );
    });
  });

  group('Métricas por ronda', () {
    test('accuracy + missrate = 1 y se cumple el invariante de clicks', () {
      final round = RoundData.calculate(
        roundNumber: 1,
        clicks: 5,
        hits: 3,
        misses: 2,
      );
      expect(round.clicks, round.hits + round.misses);
      expect(round.accuracy + round.missrate, closeTo(1.0, 1e-9));
      expect(round.accuracy, closeTo(0.6, 1e-9));
    });

    test('una ronda sin respuestas no divide por cero', () {
      final round = RoundData.calculate(
        roundNumber: 1,
        clicks: 0,
        hits: 0,
        misses: 0,
      );
      expect(round.accuracy, 0.0);
      expect(round.missrate, 0.0);
    });
  });

  group('Demografía del niño (features del modelo ML)', () {
    test('gender, nativeLang, otherLang y consent sobreviven el viaje '
        'a SQLite', () {
      final child = ChildProfile(
        id: 'c1',
        tutorId: 't1',
        name: 'Test',
        age: 8,
        gender: 'Female',
        nativeLang: false,
        otherLang: true,
        consent: true,
        createdAt: DateTime(2026, 1, 1),
      );

      final restored = ChildProfile.fromMap(child.toMap());

      expect(restored.gender, 'Female');
      expect(restored.nativeLang, false);
      expect(restored.otherLang, true);
      expect(restored.consent, true);
    });

    test('filas antiguas sin columnas de idioma usan valores por defecto',
        () {
      final restored = ChildProfile.fromMap({
        'id': 'c1',
        'tutorId': 't1',
        'name': 'Test',
        'age': 8,
        'createdAt': DateTime(2026, 1, 1).toIso8601String(),
      });

      expect(restored.gender, 'Male');
      expect(restored.nativeLang, true);
      expect(restored.otherLang, false);
      expect(restored.consent, false);
    });
  });

  group('Tipos de resultado (cribado vs práctica)', () {
    test('kind sobrevive la serialización y distingue la práctica', () {
      final practice = ActivityResult(
        activityId: 'memory',
        activityName: 'Memoria',
        timestamp: DateTime(2026, 1, 1),
        result: 'PRÁCTICA',
        probability: 0,
        confidence: 0,
        kind: ActivityResultKind.practice,
        details: const {'averageAccuracy': 0.8},
        duration: const Duration(minutes: 3),
      );

      final restored = ActivityResult.fromJson(practice.toJson());
      expect(restored.isPractice, true);
      expect(restored.kind, ActivityResultKind.practice);
    });

    test('resultados antiguos sin kind se tratan como cribado', () {
      final restored = ActivityResult.fromJson({
        'activityId': 'screening_test',
        'activityName': 'Test',
        'timestamp': DateTime(2026, 1, 1).toIso8601String(),
        'result': 'NO',
        'probability': 12.0,
        'confidence': 80.0,
        'details': <String, dynamic>{},
        'durationSeconds': 600,
      });

      expect(restored.isPractice, false);
      expect(restored.kind, ActivityResultKind.screening);
    });
  });
}
