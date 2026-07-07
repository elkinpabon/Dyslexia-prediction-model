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
    defaultValue: "http://10.40.13.232:8080/api",
  );

  /// Clave compartida con el backend (header X-Api-Key). Sobreescribir en
  /// producción: `--dart-define=API_KEY=clave-secreta`
  static const String apiKey = String.fromEnvironment(
    'API_KEY',
    defaultValue: 'dyslexia-dev-key',
  );

  static const Duration apiTimeout = Duration(seconds: 30);

  // ---- IDs de actividad ----
  static const String activitySequence = "sequence";
  static const String activityMirror = "mirror";
  static const String activityRhythm = "rhythm";
  static const String activitySpeed = "speed";
  static const String activityMemory = "memory";
  static const String activityText = "text";

  // ---- Reconocimiento de voz ----
  static const String speechLocale = "es-ES";
  static const Duration speechTimeout = Duration(seconds: 30);
  static const Duration speechPauseDuration = Duration(seconds: 3);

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

  // ---- Claves de almacenamiento ----
  static const String keyUserProfile = "user_profile";
  static const String keyActivityHistory = "activity_history";
  static const String keyStatistics = "statistics";
  static const String keyFirstLaunch = "first_launch";
  static const String keySoundEnabled = "sound_enabled";
  static const String keyVoiceEnabled = "voice_enabled";
  static const String keyUserId = "user_id";
  static const String keyIsLoggedIn = "is_logged_in";
  static const String keySelectedChildId = "selected_child_id";

  // ---- Niveles de riesgo ----
  static const double lowRiskThreshold = 0.3;
  static const double highRiskThreshold = 0.7;
}
