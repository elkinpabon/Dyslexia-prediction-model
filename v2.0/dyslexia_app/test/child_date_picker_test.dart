import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dyslexia_app/core/theme/app_theme.dart';
import 'package:dyslexia_app/data/models/child_profile.dart';
import 'package:dyslexia_app/features/profile/widgets/child_form_sheet.dart';

// Usa la implementación base de clamp, como el escalador de Android.
class _DeviceTextScaler extends TextScaler {
  const _DeviceTextScaler(this.factor);

  final double factor;

  @override
  double scale(double fontSize) => fontSize * factor;

  @override
  double get textScaleFactor => factor;
}

void main() {
  for (final size in [const Size(568, 320), const Size(1280, 800)]) {
    testWidgets('Selecciona nacimiento en horizontal $size', (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          supportedLocales: const [Locale('es')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const _DeviceTextScaler(
                1.3,
              ).clamp(minScaleFactor: 1, maxScaleFactor: 1.3),
            ),
            child: child!,
          ),
          home: const Scaffold(body: ChildFormSheet()),
        ),
      );

      final dateField = find.text('Seleccionar fecha de nacimiento');
      await tester.ensureVisible(dateField);
      await tester.tap(dateField);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(DatePickerDialog), findsOneWidget);

      await tester.tap(find.text('1').last);
      await tester.tap(find.text('Aplicar fecha'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(DatePickerDialog), findsNothing);
      final now = DateTime.now();
      expect(
        find.text('Fecha: 1/${now.month}/${now.year - 8}'),
        findsOneWidget,
      );
    });
  }

  test('La edad sale de la fecha de nacimiento y se limita a 7–12', () {
    final now = DateTime.now();
    ChildProfile born(DateTime? date, {int age = 8}) => ChildProfile.fromMap({
      'id': 'n',
      'tutorId': 't',
      'name': 'Perfil',
      'age': age,
      'dateOfBirth': date?.toIso8601String(),
      'createdAt': now.toIso8601String(),
    });
    // Cumple hoy y cumple mañana.
    final today = DateTime(now.year - 7, now.month, now.day);
    final tomorrow = DateTime(now.year - 13, now.month, now.day + 1);
    expect(born(today).age, 7);
    expect(born(tomorrow).age, 12);
    expect(born(DateTime(now.year - 13, now.month, now.day)).age, 13);
    expect(born(null, age: 9).age, 9);
    expect([null, 6, 13].any(ChildProfile.isTargetAge), isFalse);
    expect([7, 12].every(ChildProfile.isTargetAge), isTrue);
  });

  testWidgets('Edad obligatoria y selector de años cumplidos', (tester) async {
    await tester.binding.setSurfaceSize(const Size(640, 320));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: ChildFormSheet()),
      ),
    );

    await tester.ensureVisible(find.text('Crear'));
    await tester.tap(find.text('Crear'));
    await tester.pumpAndSettle();

    final error = find.text('Selecciona una edad entre 7 y 12 años.');
    expect(error, findsOneWidget);
    final select = find.byType(DropdownButton<int>);
    expect(
      tester.widget<DropdownButton<int>>(select).items!.map((i) => i.value),
      [7, 8, 9, 10, 11, 12],
    );
    await tester.ensureVisible(select);
    await tester.tap(select);
    await tester.pumpAndSettle();
    await tester.tap(find.text('7').last);
    await tester.pumpAndSettle();
    expect(error, findsNothing);
    expect(tester.takeException(), isNull);
  });
}
