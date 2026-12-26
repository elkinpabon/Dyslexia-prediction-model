import 'package:dyslexia_app/core/theme/app_theme.dart';
import 'package:dyslexia_app/data/services/api_service.dart';
import 'package:dyslexia_app/data/services/audio/audio_service.dart';
import 'package:dyslexia_app/features/auth/screens/register_screen.dart';
import 'package:dyslexia_app/features/auth/screens/terms_screen.dart';
import 'package:dyslexia_app/features/games/screens/games_menu_screen.dart';
import 'package:dyslexia_app/features/home/screens/home_screen.dart';
import 'package:dyslexia_app/features/home/widgets/home_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _AvailableApi implements ApiService {
  @override
  Future<bool> checkHealth() async => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// El entorno de pruebas no tiene reproductor de audio.
class _SilentAudio implements AudioService {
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
  Future<void> stopSpeaking({Object? owner}) async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(() => AudioService.debugOverride = _SilentAudio());
  tearDown(() => AudioService.debugOverride = null);

  for (final size in [const Size(568, 320), const Size(1280, 800)]) {
    testWidgets('Ayuda y conexión desde el inicio en $size', (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        Provider<ApiService>.value(
          value: _AvailableApi(),
          child: MaterialApp(
            theme: size.width < 600 ? AppTheme.dark : AppTheme.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(1.3)),
              child: child!,
            ),
            home: const HomeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Actividades'), findsOneWidget);
      expect(find.text('Más información'), findsNWidgets(2));
      final header = tester.getRect(find.byType(HomeHeader));
      final profile = tester.getCenter(find.text('Crear perfil'));
      final connection = tester.getCenter(
        find.byTooltip('Estado de conexión: Servicio disponible'),
      );
      final account = tester.getCenter(find.byTooltip('Opciones de cuenta'));
      expect(profile.dx, lessThan(header.center.dx));
      expect(connection.dx, greaterThan(header.center.dx));
      expect(account.dx, greaterThan(connection.dx));
      expect(account.dy, closeTo(profile.dy, 20));
      final helpButtons = {
        'Guía para docentes': '1. Abre Perfiles',
        '¿Qué es la prueba de cribado?': 'Qué incluye',
        '¿Para qué sirven los juegos?': 'Qué puedes practicar',
      };
      for (final entry in helpButtons.entries) {
        final button = find.byTooltip(entry.key);
        await tester.ensureVisible(button);
        expect(button.hitTestable(), findsOneWidget);
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(find.textContaining(entry.value), findsOneWidget);
        await tester.tap(find.text('Entendido'));
        await tester.pumpAndSettle();
      }
      final status = find.byTooltip('Estado de conexión: Servicio disponible');
      await tester.ensureVisible(status);
      await tester.tap(status);
      await tester.pumpAndSettle();
      expect(find.text('Servicio disponible'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Catálogo de juegos legible con texto ampliado en $size', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(1.3)),
            child: child!,
          ),
          home: const GamesMenuScreen(userId: 'tutor', childId: 'child'),
        ),
      );
      await tester.pumpAndSettle();
      final lastGame = find.text('Errores Ortográficos');
      await tester.ensureVisible(lastGame);
      expect(lastGame.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Los controles superiores caben con texto grande en poco ancho', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(448, 300));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      Provider<ApiService>.value(
        value: _AvailableApi(),
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: const HomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final profile = find.text('Crear perfil');
    final connection = find.byTooltip(
      'Estado de conexión: Servicio disponible',
    );
    final account = find.byTooltip('Opciones de cuenta');
    expect(profile.hitTestable(), findsOneWidget);
    expect(connection.hitTestable(), findsOneWidget);
    expect(account.hitTestable(), findsOneWidget);
    expect(
      tester.getCenter(profile).dy,
      lessThan(tester.getCenter(account).dy),
    );
    await tester.tap(account);
    await tester.pumpAndSettle();
    expect(find.text('Mi perfil'), findsOneWidget);
    expect(find.text('Cerrar sesión'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('El registro muestra términos y requiere aceptación', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(640, 360));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const RegisterScreen()),
    );
    await tester.pumpAndSettle();

    final terms = find.text('Leer términos y condiciones');
    await tester.ensureVisible(terms);
    await tester.tap(terms);
    await tester.pumpAndSettle();
    expect(find.text('Términos y condiciones'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
      isFalse,
    );

    final submit = find.text('Crear Cuenta');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(
      find.text('Acepta los términos para crear tu cuenta.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Los apartados de términos se despliegan con texto ampliado', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(568, 320));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!,
        ),
        home: const TermsScreen(),
      ),
    );
    await tester.pumpAndSettle();

    final section = find.text('Conexión y disponibilidad');
    await tester.scrollUntilVisible(section.hitTestable(), 100);
    await tester.pumpAndSettle();
    await tester.tap(section);
    await tester.pumpAndSettle();
    final text = find.textContaining('El acceso a la cuenta');
    await tester.scrollUntilVisible(text.hitTestable(), 90);
    expect(text.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Los cinco juegos se abren en un celular horizontal', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final previousHandler = FlutterError.onError;
    FlutterError.onError = (details) {
      FlutterError.dumpErrorToConsole(details, forceReport: true);
      previousHandler?.call(details);
    };
    try {
      await tester.binding.setSurfaceSize(const Size(568, 320));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(1.3)),
            child: child!,
          ),
          home: const GamesMenuScreen(userId: 'tutor', childId: 'child'),
        ),
      );
      await tester.pumpAndSettle();

      for (final title in [
        'Discriminación Visual',
        'Sonido-Letra',
        'Memoria Secuencial',
        'Dictado Auditivo',
        'Errores Ortográficos',
      ]) {
        final game = find.text(title);
        await tester.ensureVisible(game);
        await tester.tap(game);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));
        await tester.pump(const Duration(milliseconds: 450));
        final start = find.text('A jugar');
        await tester.ensureVisible(start);
        await tester.tap(start);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(milliseconds: 600));
        expect(tester.takeException(), isNull, reason: title);
        await tester.tap(find.byIcon(Icons.arrow_back_rounded));
        await tester.pumpAndSettle();
      }
    } finally {
      FlutterError.onError = previousHandler;
    }
  });
}
