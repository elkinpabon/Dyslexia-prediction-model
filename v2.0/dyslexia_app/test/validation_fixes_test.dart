import 'package:dyslexia_app/core/theme/app_theme.dart';
import 'package:dyslexia_app/data/models/activity_result.dart';
import 'package:dyslexia_app/data/models/round_data.dart';
import 'package:dyslexia_app/features/auth/screens/register_screen.dart';
import 'package:dyslexia_app/features/games/widgets/recent_activities.dart';
import 'package:dyslexia_app/features/home/widgets/main_menu_card.dart';
import 'package:dyslexia_app/features/results/widgets/celebration_header.dart';
import 'package:dyslexia_app/features/results/widgets/rounds_breakdown_list.dart';
import 'package:dyslexia_app/features/screening/models/screening_phase.dart';
import 'package:dyslexia_app/features/statistics/screens/child_statistics_screen.dart';
import 'package:dyslexia_app/features/statistics/widgets/activity_style.dart';
import 'package:dyslexia_app/shared/widgets/feedback/teacher_help_button.dart';
import 'package:dyslexia_app/shared/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

ActivityResult _screening(String level, double probability, {int day = 1}) =>
    ActivityResult(
      activityId: 'screening_test',
      activityName: 'Prueba de cribado',
      timestamp: DateTime(2026, 12, day),
      result: 'NO',
      probability: probability,
      confidence: 60,
      details: {'risk_level': level},
      duration: const Duration(minutes: 8),
    );

Widget _app(Widget child) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(body: child),
);

/// Correcciones de la validación en dispositivo: cada prueba fija uno de los
/// fallos encontrados para que no vuelva a aparecer.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('resumen de estadísticas', () {
    testWidgets('una prueba no concluyente no se muestra como probabilidad', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          ScreeningSummaryTab(
            results: [_screening(RiskLevel.inconclusive, 1.8)],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('no concluyente'), findsOneWidget);
      expect(find.text('Sin dato'), findsOneWidget);
      expect(find.textContaining('1.8'), findsNothing);
      // Ni visto verde ni gráfica: no hay nada que celebrar ni que trazar.
      expect(find.byIcon(Icons.check_circle_rounded), findsNothing);
      expect(find.text('Evolución de la probabilidad estimada'), findsNothing);
    });

    testWidgets('el promedio solo cuenta las pruebas concluyentes', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          ScreeningSummaryTab(
            results: [
              _screening(RiskLevel.inconclusive, 1.8),
              _screening(RiskLevel.low, 10, day: 2),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('1 de 2 pruebas fue no concluyente'),
        findsOneWidget,
      );
      expect(find.text('10.0%'), findsWidgets);
      expect(find.text('5.9%'), findsNothing);
    });
  });

  group('pantalla de resultados', () {
    testWidgets('el cribado no felicita: solo confirma que terminó', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const CelebrationHeader(
            activityName: 'Prueba de cribado',
            roundsCompleted: 32,
            celebrate: false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Prueba completada'), findsOneWidget);
      expect(find.text('¡Lo lograste!'), findsNothing);
      expect(find.byIcon(Icons.emoji_events_rounded), findsNothing);

      // Los juegos de práctica conservan la celebración.
      await tester.pumpWidget(
        _app(
          const CelebrationHeader(activityName: 'Dictado', roundsCompleted: 10),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('¡Lo lograste!'), findsOneWidget);
      expect(find.byIcon(Icons.emoji_events_rounded), findsOneWidget);
    });

    testWidgets('el detalle de las 32 tareas empieza plegado', (tester) async {
      final rounds = [
        for (var i = 1; i <= 32; i++)
          RoundData.calculate(roundNumber: i, clicks: 2, hits: 1, misses: 1),
      ];
      await tester.pumpWidget(
        _app(
          SingleChildScrollView(
            child: RoundsBreakdownList(rounds: rounds, collapsible: true),
          ),
        ),
      );
      expect(find.text('Detalle de las 32 tareas'), findsOneWidget);
      expect(find.textContaining('Toques:'), findsNothing);

      await tester.tap(find.text('Ver'));
      await tester.pump();
      expect(find.textContaining('Toques:'), findsNWidgets(32));
      expect(find.text('Ocultar'), findsOneWidget);
    });
  });

  group('registro', () {
    Future<void> openRegister(WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1280, 800);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const RegisterScreen()),
      );
      await tester.pumpAndSettle();
    }

    Finder field(String label) => find.descendant(
      of: find.widgetWithText(AppTextField, label),
      matching: find.byType(EditableText),
    );

    testWidgets('escribir en un campo no marca en rojo los demás', (
      tester,
    ) async {
      await openRegister(tester);
      await tester.enterText(field('Nombre Completo'), 'A');
      await tester.pumpAndSettle();

      for (final error in [
        'La edad es requerida',
        'Usa entre 3 y 64 caracteres',
        'El email es requerido',
        'La contraseña es requerida',
        'Confirma tu contraseña',
        'Acepta los términos para crear tu cuenta.',
      ]) {
        expect(find.text(error), findsNothing, reason: error);
      }

      // Al enviar el formulario incompleto sí se señalan todos.
      final submit = find.text('Crear Cuenta');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.text('La edad es requerida'), findsOneWidget);
      expect(find.text('El email es requerido'), findsOneWidget);
      expect(
        find.text('Acepta los términos para crear tu cuenta.'),
        findsOneWidget,
      );
    });

    testWidgets('«siguiente» desde Contraseña va a Confirmar Contraseña', (
      tester,
    ) async {
      await openRegister(tester);
      await tester.ensureVisible(field('Contraseña'));
      await tester.tap(field('Contraseña'));
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pump();

      expect(
        tester
            .widget<EditableText>(field('Confirmar Contraseña'))
            .focusNode
            .hasFocus,
        isTrue,
      );
    });

    testWidgets('al abrir los términos no queda ningún campo activo', (
      tester,
    ) async {
      await openRegister(tester);
      await tester.tap(field('Nombre Completo'));
      await tester.pump();
      expect(tester.testTextInput.isVisible, isTrue);

      final terms = find.text('Leer términos y condiciones');
      await tester.ensureVisible(terms);
      await tester.tap(terms);
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Sin foco, el teclado no vuelve a tapar la casilla de aceptación.
      expect(tester.testTextInput.isVisible, isFalse);
      expect(
        tester
            .widget<EditableText>(field('Nombre Completo'))
            .focusNode
            .hasFocus,
        isFalse,
      );
    });
  });

  testWidgets('las tarjetas del menú tienen color e icono propios', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      _app(
        Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 420,
            child: MainMenuCard(
              title: 'Juegos de práctica',
              subtitle: '5 actividades lúdicas',
              description: 'Practica letras, sonidos y palabras a tu ritmo.',
              icon: Icons.sports_esports_rounded,
              gradient: AppColors.menuGamesGradient,
              actionLabel: 'Elegir juego',
              helpTopic: TeacherHelp.practice,
              onTap: () => taps++,
            ),
          ),
        ),
      ),
    );
    expect(find.byIcon(Icons.sports_esports_rounded), findsOneWidget);
    expect(find.byType(KidsMascot), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('Juegos de práctica')).style?.color,
      Colors.white,
    );
    await tester.tap(find.text('Elegir juego'));
    expect(taps, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('el botón de la tarjeta nunca se sale de ella', (tester) async {
    for (final width in [220.0, 260.0, 340.0, 520.0]) {
      for (final scale in [1.0, 1.3, 2.0]) {
        await tester.pumpWidget(
          _app(
            MediaQuery(
              data: MediaQueryData(
                size: const Size(640, 360),
                textScaler: TextScaler.linear(scale),
              ),
              child: SingleChildScrollView(
                child: Align(
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: width,
                    child: MainMenuCard(
                      title: 'Prueba de cribado',
                      subtitle: '32 tareas · unos 15 minutos',
                      description: 'Identifica señales.',
                      icon: Icons.face_rounded,
                      gradient: AppColors.menuGamesGradient,
                      actionLabel: '¡Empezar la prueba!',
                      helpTopic: TeacherHelp.practice,
                      onTap: () {},
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        final card = tester.getRect(find.byType(MainMenuCard));
        final button = tester.getRect(find.byType(PlayButton));
        final label = tester.getRect(find.text('¡Empezar la prueba!'));
        final reason = 'ancho $width, texto ×$scale';
        expect(card.contains(button.topLeft), isTrue, reason: reason);
        expect(card.contains(button.bottomRight), isTrue, reason: reason);
        expect(button.contains(label.topLeft), isTrue, reason: reason);
        expect(button.contains(label.bottomRight), isTrue, reason: reason);
        expect(tester.takeException(), isNull, reason: reason);
      }
    }
  });

  testWidgets('pruebas y juegos sin terminar van en paneles distintos', (
    tester,
  ) async {
    RecentActivityEntry entry(String title, int hour) => RecentActivityEntry(
      title: title,
      done: 3,
      total: 10,
      unit: 'rondas',
      icon: Icons.star_rounded,
      color: AppColors.primary,
      savedAt: DateTime(2026, 1, 1, hour),
      onOpen: () {},
    );
    await tester.pumpWidget(
      _app(
        SingleChildScrollView(
          child: Column(
            children: [
              const RecentActivities(
                title: 'Pruebas sin terminar',
                entries: [],
                emptyMessage: 'No hay ninguna prueba a medias.',
              ),
              RecentActivities(
                entries: [entry('Antiguo', 8), entry('Reciente', 9)],
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No hay ninguna prueba a medias.'), findsOneWidget);
    expect(find.text('Juegos sin terminar'), findsOneWidget);
    expect(find.text('3 de 10 rondas'), findsNWidgets(2));
    expect(
      tester.getTopLeft(find.text('Reciente')).dy,
      lessThan(tester.getTopLeft(find.text('Antiguo')).dy),
    );
    expect(tester.takeException(), isNull);
  });

  test('las instrucciones describen lo que el niño realmente hace', () {
    String intro(ScreeningPhase phase) => ScreeningPhases.of(phase).introVoice;

    // Textos heredados de versiones anteriores de las tareas.
    for (final config in ScreeningPhases.all) {
      for (final stale in [
        'dos imágenes',
        'escucharás varias opciones',
        'números',
        'teclado',
        'aparecerán rápidamente',
        'Nivel 1',
      ]) {
        expect(
          '${config.introTitle} ${config.introDetail} ${config.introVoice}',
          isNot(contains(stale)),
          reason: '${config.label}: $stale',
        );
      }
      // Lo que se lee en voz alta es lo mismo que se muestra.
      expect(config.introVoice, config.introDetail);
    }
    expect(intro(ScreeningPhase.visual), contains('letras'));
    expect(intro(ScreeningPhase.memory), contains('letras'));
    expect(intro(ScreeningPhase.dictation), contains('Toca la que está bien'));
    expect(intro(ScreeningPhase.speed), contains('tiene un error'));
    expect(intro(ScreeningPhase.completeWord), contains('Toca la letra'));
  });

  test('El historial nombra la prueba, no su identificador interno', () {
    expect(ActivityStyle.of('screening_test').label, 'Prueba de cribado');
  });
}
