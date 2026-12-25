import 'dart:convert';

import 'package:dyslexia_app/core/router/app_router.dart';
import 'package:dyslexia_app/core/theme/app_theme.dart';
import 'package:dyslexia_app/data/models/user_profile.dart';
import 'package:dyslexia_app/data/services/api_service.dart';
import 'package:dyslexia_app/data/services/db/storage_service.dart';
import 'package:dyslexia_app/features/home/screens/home_screen.dart';
import 'package:dyslexia_app/features/home/widgets/floating_home_nav.dart';
import 'package:dyslexia_app/features/learning/screens/teacher_profile_screen.dart';
import 'package:dyslexia_app/features/settings/screens/settings_screen.dart';
import 'package:dyslexia_app/features/updates/services/apk_update_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _AvailableApi implements ApiService {
  @override
  Future<bool> checkHealth() async => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final teacherProfile = UserProfile(
    id: 'teacher-1',
    name: 'Docente',
    age: 35,
    createdAt: DateTime(2026, 1, 1),
    username: 'docente',
    email: 'docente@example.test',
    isTeacher: true,
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'user_profile': jsonEncode(teacherProfile.toJson()),
    });
    await StorageService().initialize();
  });

  ApkUpdateService upToDateService() => ApkUpdateService(
    client: MockClient((_) async => http.Response(
      jsonEncode({'success': true, 'data': null}),
      200,
    )),
    installedVersion: () async => 3,
  );

  testWidgets('Inicio docente muestra el menú flotante inferior completo', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(568, 320));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final routes = <String>[];
    await tester.pumpWidget(
      Provider<ApiService>.value(
        value: _AvailableApi(),
        child: MaterialApp(
          theme: AppTheme.light,
          home: const HomeScreen(),
          onGenerateRoute: (settings) {
            routes.add(settings.name ?? '');
            return MaterialPageRoute<void>(
              builder: (_) => Scaffold(
                appBar: AppBar(),
                body: Center(child: Text('Ruta ${settings.name}')),
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(FloatingHomeNav), findsOneWidget);
    expect(find.text('Inicio'), findsOneWidget);
    expect(find.text('Perfiles'), findsOneWidget);
    expect(find.text('Perfil docente'), findsOneWidget);
    expect(find.text('Configuración'), findsOneWidget);
    expect(find.text('Seguimiento de estudiantes'), findsNothing);
    expect(find.text('DyslexiaApp'), findsNothing);

    await tester.tap(find.text('Perfil docente'));
    await tester.pumpAndSettle();
    expect(routes, contains(AppRoutes.teacherProfile));
    expect(find.text('Ruta ${AppRoutes.teacherProfile}'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Configuración'));
    await tester.pumpAndSettle();
    expect(routes, contains(AppRoutes.settings));
    expect(tester.takeException(), isNull);
  });

  testWidgets('familias no ven la opción Perfil docente en el menú', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(568, 320));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var selected = HomeSection.home;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => FloatingHomeNav(
              selected: selected,
              isTeacher: false,
              onSelected: (section) => setState(() => selected = section),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Inicio'), findsOneWidget);
    expect(find.text('Perfiles'), findsOneWidget);
    expect(find.text('Configuración'), findsOneWidget);
    expect(find.text('Perfil docente'), findsNothing);

    await tester.tap(find.text('Configuración'));
    await tester.pumpAndSettle();
    expect(selected, HomeSection.settings);
    expect(tester.takeException(), isNull);
  });

  for (final size in [const Size(568, 320), const Size(1280, 800)]) {
    testWidgets('Configuración se ve completa en $size', (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: SettingsScreen(
            isTeacher: false,
            updateService: upToDateService(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Configuración'), findsWidgets);
      expect(find.text('Tema de la app'), findsOneWidget);
      expect(find.text('Volumen de los sonidos'), findsOneWidget);
      expect(find.text('Mi perfil'), findsOneWidget);
      expect(find.text('Acerca de DyslexiaApp'), findsOneWidget);
      expect(find.text('Buscar actualizaciones'), findsOneWidget);
      expect(find.text('Perfil docente'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Perfil docente contiene Seguimiento de estudiantes', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(568, 320));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const TeacherProfileScreen(),
        onGenerateRoute: (settings) => MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            body: Center(child: Text('Ruta ${settings.name}')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Perfil docente'), findsWidgets);
    expect(find.text('Seguimiento de estudiantes'), findsOneWidget);
    expect(find.text('Gestionar perfiles'), findsOneWidget);

    await tester.ensureVisible(find.text('Seguimiento de estudiantes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Seguimiento de estudiantes'));
    await tester.pumpAndSettle();
    expect(find.text('Ruta ${AppRoutes.learning}'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
