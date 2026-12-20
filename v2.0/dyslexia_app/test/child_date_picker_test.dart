import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dyslexia_app/core/theme/app_theme.dart';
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

    final error = find.text('Selecciona una edad entre 1 y 25 años.');
    expect(error, findsOneWidget);
    final select = find.byType(DropdownButton<int>);
    await tester.ensureVisible(select);
    await tester.tap(select);
    await tester.pumpAndSettle();
    await tester.tap(find.text('3').last);
    await tester.pumpAndSettle();
    expect(error, findsNothing);
    expect(tester.takeException(), isNull);
  });
}
