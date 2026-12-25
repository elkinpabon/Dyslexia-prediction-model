import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import 'sound_settings.dart';

/// Efectos de sonido de la app. Los archivos se generan con
/// `tool/generar_sonidos.py`.
enum Sfx {
  /// Toque en un botón, una tarjeta o una opción.
  tap('tap', 0.75),

  /// Respuesta correcta en un juego.
  success('success', 1.0),

  /// Respuesta incorrecta en un juego: suave, no castiga.
  oops('oops', 0.9),

  /// Juego terminado.
  win('win', 1.0);

  final String file;

  /// Volumen relativo del sonido; se multiplica por el de Configuración.
  final double volume;
  const Sfx(this.file, this.volume);
}

/// Reproductor inyectable: las pruebas no dependen del plugin de audio.
abstract class SfxDriver {
  Future<void> preload();

  /// Reproduce [sound] con [volume] entre 0 y 1.
  Future<void> play(Sfx sound, double volume);
}

/// Punto único para los efectos de sonido.
///
/// Reproducir nunca bloquea ni falla hacia quien llama: si el audio no está
/// disponible, la app sigue igual pero en silencio. El volumen lo fija
/// [SoundSettings]; en silencio no se reproduce nada.
///
/// En el cribado solo suena [Sfx.tap], que es idéntico para cualquier
/// respuesta. [Sfx.success] y [Sfx.oops] son solo de los juegos: en la prueba
/// acertar y fallar deben percibirse igual.
class SoundEffects {
  const SoundEffects._();

  /// Sustituye el reproductor en las pruebas.
  @visibleForTesting
  static SfxDriver? debugOverride;

  static SfxDriver? _native;

  static SfxDriver? get _driver {
    if (debugOverride != null) return debugOverride;
    // `flutter test` no tiene plugin de audio.
    if (kIsWeb || Platform.environment.containsKey('FLUTTER_TEST')) return null;
    return _native ??= _NativeSfxDriver();
  }

  /// Carga los sonidos para que el primero no llegue tarde.
  static void preload() => _run((driver) => driver.preload());

  static void play(Sfx sound) {
    final master = SoundSettings.instance.volume;
    if (master <= 0) return;
    _run((driver) => driver.play(sound, sound.volume * master));
  }

  static void _run(Future<void> Function(SfxDriver) action) {
    final driver = _driver;
    if (driver == null) return;
    unawaited(
      Future.sync(() => action(driver)).catchError((Object error) {
        debugPrint('Efecto de sonido no disponible: $error');
      }),
    );
  }
}

class _NativeSfxDriver implements SfxDriver {
  final Map<Sfx, Future<AudioPlayer>> _players = {};

  Future<AudioPlayer> _player(Sfx sound) =>
      _players[sound] ??= _create(sound).catchError((Object error) {
        _players.remove(sound); // Reintentar en el siguiente toque.
        throw error;
      });

  Future<AudioPlayer> _create(Sfx sound) async {
    final player = AudioPlayer();
    if (defaultTargetPlatform == TargetPlatform.android) {
      await player.setAudioContext(
        AudioContext(
          // Sin foco de audio: el efecto se mezcla con la voz de las
          // instrucciones en lugar de interrumpirla.
          android: const AudioContextAndroid(
            contentType: AndroidContentType.sonification,
            usageType: AndroidUsageType.game,
            audioFocus: AndroidAudioFocus.none,
          ),
        ),
      );
    }
    // Baja latencia: sonidos cortos que responden al toque.
    await player.setPlayerMode(PlayerMode.lowLatency);
    await player.setReleaseMode(ReleaseMode.stop);
    await player.setSource(AssetSource('sounds/${sound.file}.wav'));
    return player;
  }

  @override
  Future<void> preload() async {
    await Future.wait(Sfx.values.map(_player));
  }

  @override
  Future<void> play(Sfx sound, double volume) async {
    final player = await _player(sound);
    // En baja latencia no hay aviso de fin: se detiene y se relanza.
    await player.stop();
    await player.setVolume(volume);
    await player.resume();
  }
}
