import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'data/services/api_service.dart';
import 'data/services/audio/audio_service.dart';
import 'data/services/db/database_service.dart';
import 'data/services/db/storage_service.dart';
import 'features/auth/screens/forgot_password_screen.dart';
import 'features/auth/screens/login_screen.dart';
import 'features/auth/screens/register_screen.dart';
import 'features/home/screens/home_screen.dart';
import 'features/profile/screens/child_profile_screen.dart';
import 'features/profile/screens/parent_profile_screen.dart';
import 'features/settings/screens/about_screen.dart';
import 'features/settings/screens/settings_screen.dart';
import 'shared/widgets/speech_error_listener.dart';
import 'shared/widgets/auth_session_listener.dart';
import 'data/services/auth/mobile_api_client.dart';
import 'data/services/auth/student_session_client.dart';
import 'features/learning/screens/learning_dashboard_screen.dart';
import 'features/learning/screens/student_access_screen.dart';
import 'features/learning/screens/teacher_profile_screen.dart';

final _messengerKey = GlobalKey<ScaffoldMessengerState>();
final _navigatorKey = GlobalKey<NavigatorState>();

/// Raíz de la aplicación: providers de servicios + MaterialApp.
///
/// El bootstrap (orientación, servicios) vive en main.dart; aquí solo se
/// compone la app. Las rutas nombradas usan [AppPageRoute] para que todas
/// las transiciones compartan el mismo lenguaje de motion.
class DyslexiaApp extends StatelessWidget {
  final ThemeController? themeController;

  const DyslexiaApp({super.key, this.themeController});

  @override
  Widget build(BuildContext context) {
    final controller = themeController ?? ThemeController.instance;
    return MultiProvider(
      providers: [
        Provider<ApiService>(create: (_) => ApiService()),
        Provider<AudioService>(create: (_) => AudioService()),
        Provider<StorageService>(create: (_) => StorageService()),
        Provider<DatabaseService>(create: (_) => DatabaseService()),
      ],
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => MaterialApp(
          scaffoldMessengerKey: _messengerKey,
          navigatorKey: _navigatorKey,
          title: 'DyslexiaApp',
          supportedLocales: const [Locale('es')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: controller.themeMode,
          themeAnimationDuration: AppMotion.slow,
          themeAnimationCurve: AppMotion.emphasized,
          // Accesibilidad: se respeta la escala de texto del sistema hasta
          // +30%; más allá, las cuadrículas de los juegos romperían su
          // layout en tablets landscape (limitación declarada).
          builder: (context, child) {
            final media = MediaQuery.of(context);
            return MediaQuery(
              data: media.copyWith(
                textScaler: media.textScaler.clamp(
                  minScaleFactor: 1.0,
                  maxScaleFactor: 1.3,
                ),
              ),
              child: AuthSessionListener(
                navigatorKey: _navigatorKey,
                child: SpeechErrorListener(
                  messengerKey: _messengerKey,
                  child: child!,
                ),
              ),
            );
          },
          home: _initialScreen(),
          onGenerateRoute: _onGenerateRoute,
        ),
      ),
    );
  }

  /// Sesión persistente: si hay un tutor con sesión iniciada se entra
  /// directo al inicio; el login solo aparece tras cerrar sesión.
  Widget _initialScreen() {
    if (StudentSessionClient.shared.token != null) {
      return const StudentAccessScreen();
    }
    try {
      final profile = StorageService().getUserProfile();
      if (profile != null &&
          MobileApiClient().hasSession &&
          MobileApiClient().userId == profile.id) {
        return HomeScreen(userId: profile.id);
      }
    } catch (_) {
      // Storage sin inicializar (fallo en bootstrap): caer al login.
    }
    return const LoginScreen();
  }

  Route<dynamic>? _onGenerateRoute(RouteSettings settings) {
    final builder = switch (settings.name) {
      AppRoutes.login => (_) => const LoginScreen(),
      AppRoutes.register => (_) => const RegisterScreen(),
      AppRoutes.forgotPassword => (_) => const ForgotPasswordScreen(),
      AppRoutes.home => (_) {
        return MobileApiClient().hasSession
            ? HomeScreen(userId: MobileApiClient().userId)
            : const LoginScreen();
      },
      AppRoutes.parentProfile => (_) => const ParentProfileScreen(),
      AppRoutes.childProfile => (_) => const ChildProfileScreen(),
      AppRoutes.about => (_) => const AboutScreen(),
      AppRoutes.settings => (_) => const SettingsScreen(),
      AppRoutes.teacherProfile => (_) => const TeacherProfileScreen(),
      AppRoutes.student => (_) => StudentAccessScreen(
        initialCode: settings.arguments as String?,
      ),
      AppRoutes.learning => (_) => const LearningDashboardScreen(),
      _ => null,
    };
    if (builder == null) return null;
    return AppPageRoute(builder: builder, settings: settings);
  }
}
