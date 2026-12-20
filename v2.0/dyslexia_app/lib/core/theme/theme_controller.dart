import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Controla el tema claro/oscuro elegido dentro de la aplicación.
///
/// La elección se guarda en [SharedPreferences] para conservarla entre
/// sesiones. Mientras no se elija manualmente se respeta el tema del sistema.
class ThemeController extends ChangeNotifier {
  ThemeController();

  /// Instancia compartida por la app.
  static final ThemeController instance = ThemeController();

  static const String preferenceKey = 'app_theme_mode';

  ThemeMode _themeMode = ThemeMode.system;

  ThemeMode get themeMode => _themeMode;

  bool get isDarkMode => _themeMode == ThemeMode.dark;

  /// Carga la preferencia guardada. Si el almacenamiento no está disponible
  /// (por ejemplo en pruebas sin plugin), conserva el tema del sistema.
  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getString(preferenceKey);
      final loaded = switch (stored) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
      if (loaded != _themeMode) {
        _themeMode = loaded;
        notifyListeners();
      }
    } catch (_) {
      // Sin preferencia accesible: se mantiene el tema del sistema.
    }
  }

  /// Cambia el tema y lo persiste.
  Future<void> setThemeMode(ThemeMode mode) async {
    if (mode == _themeMode) return;
    _themeMode = mode;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      if (mode == ThemeMode.system) {
        await prefs.remove(preferenceKey);
      } else {
        await prefs.setString(
          preferenceKey,
          mode == ThemeMode.dark ? 'dark' : 'light',
        );
      }
    } catch (_) {
      // La preferencia no se pudo guardar; el cambio sigue activo en memoria.
    }
  }

  /// Alterna entre claro y oscuro tomando como referencia el brillo actual.
  Future<void> toggle(Brightness currentBrightness) {
    final next = currentBrightness == Brightness.dark
        ? ThemeMode.light
        : ThemeMode.dark;
    return setThemeMode(next);
  }
}
