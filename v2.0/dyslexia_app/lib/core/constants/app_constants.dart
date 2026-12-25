/// Constantes globales de la aplicación (configuración, no estilo).
///
/// Todo lo visual (colores, spacing, radios, motion) vive en `core/theme/`.
abstract final class AppConstants {
  // ---- API ----
  // Configurable en build/run sin tocar código:
  //   flutter run --dart-define=API_URL=http://192.168.1.50:8080/api
  //   flutter build apk --dart-define=API_URL=https://mi-backend/api
  static const String apiBaseUrl = String.fromEnvironment(
    'API_URL',
    defaultValue:
        "https://dyslexiapp-web.agreeablerock-74ad6cd1.canadacentral.azurecontainerapps.io/api",
  );

  /// Clave compartida con el backend (header X-Api-Key). Sobreescribir en
  /// producción: `--dart-define=API_KEY=clave-secreta`
  static const String apiKey = String.fromEnvironment(
    'API_KEY',
    defaultValue: 'dyslexia-dev-key',
  );

  /// El servidor se apaga cuando nadie lo usa y tarda hasta unos 50 s en
  /// volver a arrancar: la espera debe cubrir ese arranque en frío.
  static const Duration apiTimeout = Duration(seconds: 75);

  /// A partir de aquí se avisa de que el servidor está arrancando.
  static const Duration slowServerNotice = Duration(seconds: 8);

  // ---- Población objetivo del proyecto ----
  static const int minChildAge = 7;
  static const int maxChildAge = 12;

  // ---- IDs de actividad ----
  static const String activitySequence = "sequence";
  static const String activityMirror = "mirror";
  static const String activityRhythm = "rhythm";
  static const String activitySpeed = "speed";
  static const String activityMemory = "memory";
  static const String activityText = "text";

  // ---- TTS ----
  static const String ttsLanguage = "es-ES";
  static const double ttsSpeechRate = 0.5;
  static const double ttsVolume = 1.0;
  static const double ttsPitch = 1.0;

  // ---- Configuración de juego ----
  static const int speedActivityDuration = 30; // segundos
  static const int memorySequenceLength = 3;
  static const List<int> rhythmPattern = [1, 2, 1, 1];
  static const List<String> sequenceLetters = ["c", "a", "s", "a"];

  // ---- Claves de almacenamiento (solo sesión y selección; el historial
  // de resultados vive en SQLite) ----
  static const String keyUserProfile = "user_profile";
  static const String keySelectedChildId = "selected_child_id";
}
