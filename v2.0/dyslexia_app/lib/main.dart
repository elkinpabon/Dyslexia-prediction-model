import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:logger/logger.dart';

import 'app.dart';
import 'core/theme/theme_controller.dart';
import 'data/services/api_service.dart';
import 'data/services/audio/audio_service.dart';
import 'data/services/audio/sound_effects.dart';
import 'data/services/audio/sound_settings.dart';
import 'data/services/auth/mobile_auth_service.dart';
import 'data/services/auth/student_session_client.dart';
import 'data/services/db/database_service.dart';
import 'data/services/db/storage_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final logger = Logger();

  // Las actividades se usan en horizontal tanto en celulares como en tablets.
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(
    SystemUiMode.immersiveSticky,
    overlays: [],
  );

  // Inicialización tolerante a fallos: la app arranca aunque un servicio
  // falle (p. ej. sin permisos de audio) y lo reintenta bajo demanda.
  try {
    await StorageService().initialize();
  } catch (e) {
    logger.w('Error inicializando StorageService: $e');
  }

  try {
    await ThemeController.instance.load();
  } catch (e) {
    logger.w('Error cargando el tema guardado: $e');
  }

  try {
    await AudioService().initializeTts();
  } catch (e) {
    logger.w('Error inicializando AudioService: $e');
  }
  await SoundSettings.instance.load();
  SoundEffects.preload();

  try {
    await DatabaseService().database;
  } catch (e) {
    logger.w('Error inicializando DatabaseService: $e');
  }

  // El servidor puede estar en reposo: se le avisa ya, sin esperar, para
  // que haya arrancado cuando el usuario termine de entrar.
  unawaited(ApiService().checkHealth());

  try {
    await StudentSessionClient.shared.restore();
    if (StudentSessionClient.shared.token == null) {
      await MobileAuthService().restoreSession().timeout(
        const Duration(seconds: 6),
      );
    }
  } catch (error) {
    logger.w('No se pudo restaurar la sesión remota: $error');
  }
  runApp(const DyslexiaApp());
}
