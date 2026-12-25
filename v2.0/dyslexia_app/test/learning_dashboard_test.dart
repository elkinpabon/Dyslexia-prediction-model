import 'package:dyslexia_app/core/theme/app_theme.dart';
import 'package:dyslexia_app/features/learning/models/learning_dashboard.dart';
import 'package:dyslexia_app/features/learning/screens/learning_dashboard_screen.dart';
import 'package:dyslexia_app/features/learning/services/learning_repository.dart';
import 'package:dyslexia_app/features/learning/widgets/student_progress_card.dart';
import 'package:dyslexia_app/shared/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Servidor simulado: devuelve el tablero y anota qué se le pidió.
class _FakeRepository extends LearningRepository {
  final List<Map<String, dynamic>> students;
  final calls = <String>[];

  _FakeRepository(this.students);

  @override
  Future<LearningDashboard> dashboard() async => LearningDashboard.fromJson({
    'is_teacher': true,
    'classrooms': <Map<String, dynamic>>[],
    'activities': [
      {'id': 'screening_test', 'name': 'Prueba de cribado', 'rounds': 32},
      {'id': 'audio_dictation', 'name': 'Dictado auditivo', 'rounds': 10},
    ],
    'students': students,
  });

  @override
  Future<StudentCode> code(String assignmentId) async {
    calls.add('code:$assignmentId');
    return StudentCode('0038', DateTime.now().add(const Duration(minutes: 10)));
  }

  @override
  Future<void> assign(String childId, String activity) async =>
      calls.add('assign:$childId:$activity');

  @override
  Future<void> cancel(String id) async => calls.add('cancel:$id');

  @override
  Future<void> evaluate(String id) async => calls.add('evaluate:$id');

  @override
  Future<List<LearningHistoryEntry>> history(String childId) async {
    calls.add('history:$childId');
    return [];
  }
}

Map<String, dynamic> _student(
  String name, {
  String? status,
  String activity = 'audio_dictation',
  int done = 0,
  int age = 9,
}) {
  final total = activity == 'screening_test' ? 32 : 10;
  return {
    'id': name.toLowerCase(),
    'name': name,
    'age': age,
    'classroom_id': null,
    'assignment': status == null
        ? null
        : {
            'id': 'a-${name.toLowerCase()}',
            'activity': activity,
            'activity_name': activity == 'screening_test'
                ? 'Prueba de cribado'
                : 'Dictado auditivo',
            'status': status,
            'completed_rounds': done,
            'expected_rounds': total,
            'updated_at': '2026-12-24T15:30:00Z',
            'code_expires_at': null,
          },
  };
}

const _minTouch = 44.0;

void main() {
  const screens = {
    'celular pequeño (640×360)': Size(640, 360),
    'celular (891×411)': Size(891, 411),
    'tablet (1280×800)': Size(1280, 800),
  };

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<_FakeRepository> open(
    WidgetTester tester,
    Size size,
    List<Map<String, dynamic>> students, {
    ThemeData? theme,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    final repository = _FakeRepository(students);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? AppTheme.light,
        home: LearningDashboardScreen(repository: repository),
      ),
    );
    await tester.pumpAndSettle();
    return repository;
  }

  /// Detiene el refresco periódico de la pantalla antes de terminar.
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  }

  /// La lista solo construye las tarjetas visibles: desliza hasta [finder].
  Future<void> see(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  Finder inCard(String student, Finder matching) => find.descendant(
    of: find.ancestor(
      of: find.text(student),
      matching: find.byType(StudentProgressCard),
    ),
    matching: matching,
  );

  for (final MapEntry(key: name, value: size) in screens.entries) {
    testWidgets('retomar una actividad muestra el código completo en $name', (
      tester,
    ) async {
      final repository = await open(tester, size, [
        _student('Ana', status: 'stale', done: 4),
        _student('Leo'),
      ], theme: size.width < 700 ? AppTheme.dark : AppTheme.light);
      final screen = Offset.zero & size;

      expect(inCard('Ana', find.text('En pausa')), findsOneWidget);
      expect(
        inCard('Ana', find.textContaining('4 de 10 rondas')),
        findsOneWidget,
      );
      expect(
        inCard('Ana', find.textContaining('Se quedó en la ronda 5 de 10')),
        findsOneWidget,
      );

      final resume = inCard('Ana', find.text('Retomar actividad'));
      await tester.ensureVisible(resume);
      await tester.pumpAndSettle();
      await tester.tap(resume);
      await tester.pumpAndSettle();

      expect(repository.calls, ['code:a-ana']);
      final dialog = find.byType(DialogFrame);
      expect(dialog, findsOneWidget);
      expect(
        find.descendant(of: dialog, matching: find.text('Retomar actividad')),
        findsOneWidget,
      );
      expect(find.text('Ana · Dictado auditivo'), findsOneWidget);
      expect(
        find.textContaining('Continúa en la ronda 5 de 10'),
        findsOneWidget,
      );
      for (final digit in ['0', '3', '8']) {
        expect(
          find.descendant(of: dialog, matching: find.text(digit)),
          findsWidgets,
        );
      }
      expect(find.textContaining('sirve una sola vez'), findsOneWidget);

      // Las tres acciones quedan a la vista, sin deslizar, y se pueden tocar.
      for (final label in [
        'Cerrar',
        'Copiar código',
        'Usar este dispositivo',
      ]) {
        final button = find.widgetWithText(AppButton, label);
        expect(button.hitTestable(), findsOneWidget, reason: label);
        final rect = tester.getRect(button);
        expect(
          screen.contains(rect.topLeft) && screen.contains(rect.bottomRight),
          isTrue,
          reason: '«$label» se sale de la pantalla: $rect',
        );
        expect(rect.height, greaterThanOrEqualTo(_minTouch), reason: label);
      }
      expect(tester.takeException(), isNull);

      await tester.tap(find.widgetWithText(AppButton, 'Cerrar'));
      await tester.pumpAndSettle();
      expect(dialog, findsNothing);

      // Sin actividad no hay nada que retomar: solo se puede asignar.
      await see(tester, inCard('Leo', find.text('Asignar actividad')));
      expect(inCard('Leo', find.text('Retomar actividad')), findsNothing);
      await close(tester);
    });

    testWidgets('cada estado ofrece su acción y nada se desborda en $name', (
      tester,
    ) async {
      final repository = await open(tester, size, [
        _student('Ana', status: 'assigned', activity: 'screening_test'),
        _student('Beto', status: 'in_progress', done: 7),
        _student(
          'Carla',
          status: 'stale',
          activity: 'screening_test',
          done: 10,
        ),
        _student('Dani', status: 'pending_result', done: 10),
        _student('Eva', status: 'completed', done: 10),
        _student('Fede con un nombre bastante largo para la tarjeta'),
      ]);
      expect(tester.takeException(), isNull);

      expect(find.text('Todos · 6'), findsOneWidget);
      expect(find.text('Por retomar · 2'), findsOneWidget);
      expect(find.text('Por iniciar · 1'), findsOneWidget);

      await see(tester, inCard('Ana', find.text('Iniciar actividad')));
      await see(tester, inCard('Beto', find.text('Retomar actividad')));
      expect(
        inCard('Beto', find.textContaining('va en la ronda 8 de 10')),
        findsOneWidget,
      );
      await see(tester, inCard('Carla', find.text('Retomar actividad')));
      expect(
        inCard('Carla', find.textContaining('10 de 32 tareas')),
        findsOneWidget,
      );
      expect(
        inCard('Carla', find.textContaining('Se quedó en la tarea 11 de 32')),
        findsOneWidget,
      );
      await see(tester, inCard('Dani', find.text('Consultar resultado')));
      expect(inCard('Dani', find.text('Retomar actividad')), findsNothing);
      await see(tester, inCard('Eva', find.text('Asignar otra actividad')));
      expect(tester.takeException(), isNull);

      // Todos los botones de las tarjetas se pueden tocar con el dedo.
      for (final button in tester.widgetList<AppButton>(
        find.byType(AppButton),
      )) {
        final rect = tester.getRect(find.byWidget(button));
        expect(
          rect.height,
          greaterThanOrEqualTo(_minTouch),
          reason: button.label,
        );
      }

      // Con avance reciente avisa antes de cerrar la otra sesión.
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 2000));
      await tester.pumpAndSettle();
      final live = inCard('Beto', find.text('Retomar actividad'));
      await see(tester, live);
      await tester.tap(live);
      await tester.pumpAndSettle();
      expect(find.text('¿Sigue en la actividad?'), findsOneWidget);
      expect(repository.calls, isEmpty);
      await tester.tap(find.widgetWithText(AppButton, 'Esperar'));
      await tester.pumpAndSettle();
      expect(repository.calls, isEmpty);

      // El filtro deja solo las actividades a medias.
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 2000));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Por retomar · 2'));
      await tester.pumpAndSettle();
      expect(find.text('Ana'), findsNothing);
      expect(find.text('Beto'), findsOneWidget);
      await see(tester, inCard('Carla', find.text('Retomar actividad')));
      for (final other in ['Dani', 'Eva']) {
        expect(find.text(other), findsNothing);
      }
      expect(tester.takeException(), isNull);
      await close(tester);
    });
  }

  testWidgets('asignar ofrece el cribado solo dentro de la edad prevista', (
    tester,
  ) async {
    final repository = await open(tester, const Size(1280, 800), [
      _student('Leo', age: 14),
    ]);
    await tester.tap(find.text('Asignar actividad'));
    await tester.pumpAndSettle();
    expect(find.text('Solo para niños de 7 a 12 años'), findsOneWidget);
    await tester.tap(find.text('Prueba de cribado'));
    await tester.pumpAndSettle();
    expect(repository.calls, isEmpty);
    await tester.tap(find.text('Dictado auditivo'));
    await tester.pumpAndSettle();
    expect(repository.calls, ['assign:leo:audio_dictation']);
    await close(tester);
  });
}
