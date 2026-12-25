import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Volumen de los efectos de sonido elegido en Configuración.
///
/// Va de 0 (silencio) a 1 y se guarda en [SharedPreferences] para
/// conservarlo entre sesiones. No afecta a la voz de las instrucciones, que
/// hace falta para jugar y sigue el volumen del dispositivo.
class SoundSettings extends ChangeNotifier {
  SoundSettings();

  /// Instancia compartida por la app.
  static final SoundSettings instance = SoundSettings();

  static const String preferenceKey = 'sound_effects_volume';
  static const double defaultVolume = 0.7;

  /// Pasos del selector: de 10 en 10.
  static const int steps = 10;

  double _volume = defaultVolume;
  double _lastAudible = defaultVolume;

  double get volume => _volume;

  bool get isMuted => _volume <= 0;

  /// Volumen en porcentaje, redondeado al paso del selector.
  int get percent => (_volume * 100).round();

  /// Carga la preferencia guardada. Si el almacenamiento no está disponible
  /// (por ejemplo en pruebas sin plugin), conserva el volumen por defecto.
  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getDouble(preferenceKey);
      if (stored != null && stored.isFinite) _apply(stored);
    } catch (_) {
      // Sin preferencia accesible: se mantiene el volumen por defecto.
    }
  }

  /// Cambia el volumen sin guardarlo: es lo que hace el selector mientras
  /// se arrastra.
  void preview(double value) => _apply(value);

  /// Cambia el volumen y lo persiste.
  Future<void> setVolume(double value) async {
    _apply(value);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(preferenceKey, _volume);
    } catch (_) {
      // La preferencia no se pudo guardar; el cambio sigue activo en memoria.
    }
  }

  /// Silencia o recupera el último volumen audible.
  Future<void> toggleMute() => setVolume(isMuted ? _lastAudible : 0);

  void _apply(double value) {
    // Se ajusta al paso del selector para que 0 sea silencio exacto.
    final next = ((value.clamp(0.0, 1.0) * steps).round() / steps).toDouble();
    if (next > 0) _lastAudible = next;
    if (next == _volume) return;
    _volume = next;
    notifyListeners();
  }
}
