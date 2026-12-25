import 'package:dyslexia_app/core/theme/app_theme.dart';
import 'package:dyslexia_app/core/theme/theme_controller.dart';
import 'package:dyslexia_app/data/models/child_profile.dart';
import 'package:dyslexia_app/features/auth/screens/login_screen.dart';
import 'package:dyslexia_app/features/learning/screens/student_access_screen.dart';
import 'package:dyslexia_app/features/statistics/screens/child_statistics_screen.dart';
import 'package:dyslexia_app/shared/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('el tema se guarda y se recupera entre sesiones', () async {
    final first = ThemeController();
    expect(first.themeMode, ThemeMode.system);

    await first.setThemeMode(ThemeMode.dark);
    expect(first.themeMode, ThemeMode.dark);
    expect(first.isDarkMode, isTrue);

    final second = ThemeController();
    await second.load();
    expect(second.themeMode, ThemeMode.dark);

    await second.setThemeMode(ThemeMode.light);
    final third = ThemeController();
    await third.load();
    expect(third.themeMode, ThemeMode.light);
  });

  testWidgets('el botón cambia entre tema claro y oscuro con animación', (
    tester,
  ) async {
    final controller = ThemeController();
    await tester.pumpWidget(
      ListenableBuilder(
        listenable: controller,
        builder: (context, _) => MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: controller.themeMode,
          themeAnimationDuration: AppMotion.slow,
          themeAnimationCurve: AppMotion.emphasized,
          home: Scaffold(
            body: Center(child: ThemeToggleButton(controller: controller)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(ThemeToggleButton));
    expect(Theme.of(context).brightness, Brightness.light);

    await tester.tap(find.byType(ThemeToggleButton));
    await tester.pumpAndSettle();
    final darkContext = tester.element(find.byType(ThemeToggleButton));
    expect(Theme.of(darkContext).brightness, Brightness.dark);
    expect(controller.themeMode, ThemeMode.dark);

    await tester.tap(find.byType(ThemeToggleButton));
    await tester.pumpAndSettle();
    final lightContext = tester.element(find.byType(ThemeToggleButton));
    expect(Theme.of(lightContext).brightness, Brightness.light);
    expect(controller.themeMode, ThemeMode.light);
    expect(tester.takeException(), isNull);
  });

  for (final (size, brightness) in [
    (const Size(568, 320), Brightness.light),
    (const Size(1280, 800), Brightness.dark),
  ]) {
    testWidgets('el login se ve completo en $size ($brightness)', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final theme = brightness == Brightness.dark
          ? AppTheme.dark
          : AppTheme.light;
      await tester.pumpWidget(
        MaterialApp(theme: theme, home: const LoginScreen()),
      );
      await tester.pumpAndSettle();

      expect(find.byType(WaveBackground), findsOneWidget);
      expect(find.byType(ThemeToggleButton), findsOneWidget);
      expect(find.text('Inicia Sesión'), findsOneWidget);
      expect(find.text('Crear cuenta'), findsOneWidget);
      expect(find.text('¿Olvidaste tu contraseña?'), findsOneWidget);
      expect(find.text('Usuario'), findsOneWidget);
      expect(find.text('Contraseña'), findsOneWidget);
      expect(find.text('Soy estudiante'), findsOneWidget);

      final studentButton = find.text('Soy estudiante');
      await tester.ensureVisible(studentButton);
      expect(studentButton.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('el panel de código muestra los textos esperados', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(568, 320));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const StudentAccessScreen()),
    );
    await tester.pumpAndSettle();

    expect(find.byType(BotanicalBackground), findsOneWidget);
    expect(find.text('Soy estudiante'), findsOneWidget);
    expect(find.text('Código de 4 dígitos'), findsOneWidget);
    expect(find.text('Entrar'), findsOneWidget);
    expect(find.byType(EditableText), findsOneWidget);
    final enter = find.text('Entrar');
    await tester.ensureVisible(enter);
    await tester.tap(enter);
    await tester.pumpAndSettle();
    expect(find.text('Escribe los cuatro números del código.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('las pestañas de estadísticas usan la barra infantil', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final child = ChildProfile(
      id: 'child-1',
      tutorId: 'tutor-1',
      name: 'Lucía',
      age: 8,
      createdAt: DateTime(2026, 1, 1),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ChildStatisticsScreen(child: child, childId: child.id),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(KidsTabBar), findsOneWidget);
    expect(find.text('Resumen'), findsOneWidget);
    expect(find.text('Historial'), findsOneWidget);
    expect(find.text('Práctica'), findsOneWidget);

    await tester.tap(find.text('Historial'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Práctica'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
