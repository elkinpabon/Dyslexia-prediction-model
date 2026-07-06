import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dyslexia_app/core/theme/app_theme.dart';
import 'package:dyslexia_app/shared/widgets/widgets.dart';

void main() {
  group('Design system', () {
    testWidgets('AppButton renderiza y responde al tap', (tester) async {
      var pressed = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Center(
              child: AppButton(
                label: 'Continuar',
                onPressed: () => pressed = true,
              ),
            ),
          ),
        ),
      );

      expect(find.text('Continuar'), findsOneWidget);
      await tester.tap(find.byType(AppButton));
      expect(pressed, isTrue);
    });

    testWidgets('AppButton en loading no dispara onPressed', (tester) async {
      var pressed = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: AppButton(
              label: 'Guardar',
              isLoading: true,
              onPressed: () => pressed = true,
            ),
          ),
        ),
      );

      await tester.tap(find.byType(AppButton));
      expect(pressed, isFalse);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('EmptyState muestra título y acción', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: EmptyState(
              title: 'Sin perfiles',
              message: 'Crea un perfil para empezar',
              actionLabel: 'Crear perfil',
              onAction: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Sin perfiles'), findsOneWidget);
      expect(find.text('Crear perfil'), findsOneWidget);
    });

    testWidgets('Temas claro y oscuro exponen tokens semánticos',
        (tester) async {
      expect(AppTheme.light.extension<AppSemanticColors>(), isNotNull);
      expect(AppTheme.dark.extension<AppSemanticColors>(), isNotNull);
    });
  });
}
