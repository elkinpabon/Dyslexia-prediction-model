import 'package:flutter/material.dart';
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
  for (final factor in [1.0, 1.3]) {
    testWidgets('Selecciona nacimiento con escala Android $factor',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: _DeviceTextScaler(factor).clamp(
              minScaleFactor: 1,
              maxScaleFactor: 1.3,
            ),
          ),
          child: child!,
        ),
        home: const Scaffold(body: ChildFormSheet()),
      ));

      final dateField = find.text('Seleccionar fecha de nacimiento');
      await tester.ensureVisible(dateField);
      await tester.tap(dateField);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(DatePickerDialog), findsOneWidget);

      await tester.tap(find.text('1').last);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(DatePickerDialog), findsNothing);
      final now = DateTime.now();
      expect(find.text('Fecha: 1/${now.month}/${now.year}'), findsOneWidget);
    });
  }
}
