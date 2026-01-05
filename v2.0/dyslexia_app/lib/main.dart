import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'theme/app_theme.dart';
import 'screens/home/home_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/profile/parent_profile_screen.dart';
import 'screens/profile/child_profile_screen.dart';
import 'services/db/storage_service.dart';
import 'services/db/database_service.dart';
import 'services/api_service.dart';
import 'services/audio/audio_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Configurar orientación horizontal
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  // Ocultar barra de estado y botones de navegación (pantalla completa)
  await SystemChrome.setEnabledSystemUIMode(
    SystemUiMode.immersiveSticky,
    overlays: [],
  );

  // Inicializar servicios (de forma segura)
  try {
    await StorageService().initialize();
  } catch (e) {
    print('Error inicializando StorageService: $e');
  }

  try {
    await AudioService().initializeTts();
  } catch (e) {
    print('Error inicializando AudioService: $e');
  }

  // Inicializar DatabaseService al final (requiere otros servicios)
  try {
    await DatabaseService().database;
  } catch (e) {
    print('Error inicializando DatabaseService: $e');
  }

  runApp(const DyslexiaApp());
}

class DyslexiaApp extends StatelessWidget {
  const DyslexiaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<ApiService>(create: (_) => ApiService()),
        Provider<AudioService>(create: (_) => AudioService()),
        Provider<StorageService>(create: (_) => StorageService()),
        Provider<DatabaseService>(create: (_) => DatabaseService()),
      ],
      child: MaterialApp(
        title: 'DyslexiaApp',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: const LoginScreen(),
        routes: {
          '/login': (context) => const LoginScreen(),
          '/register': (context) => const RegisterScreen(),
          '/home': (context) {
            final args = ModalRoute.of(context)?.settings.arguments;
            if (args is String) {
              return HomeScreen(userId: args);
            }
            return const HomeScreen();
          },
          '/parent-profile': (context) => const ParentProfileScreen(),
          '/child-profile': (context) => const ChildProfileScreen(),
        },
      ),
    );
  }
}
