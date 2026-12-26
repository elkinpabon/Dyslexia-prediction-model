import 'dart:convert';

import 'package:flutter/services.dart';

/// Frases de Lumi grabadas dentro de la app: suenan al instante, sin conexión
/// y siempre con la toma aprobada. El dictado (letras y palabras) lo sirve el
/// servidor. Se crean con `web/backend/scripts/generar_voces.py`.
class BundledVoice {
  BundledVoice([this._bundle]);

  static final BundledVoice instance = BundledVoice();
  static const String directory = 'assets/voice';

  final AssetBundle? _bundle;
  final _audio = <String, Uint8List>{};
  Future<Map<String, dynamic>>? _index;

  AssetBundle get _assets => _bundle ?? rootBundle;

  static String key(String text) =>
      text.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

  /// Audio de [text], o `null` si no está grabado o no se puede leer.
  Future<Uint8List?> find(String text) async {
    try {
      final index = await (_index ??= _load());
      final file = index[key(text)] as String?;
      if (file == null) return null;
      // La misma instancia permite al reproductor reutilizar su archivo.
      return _audio[file] ??= Uint8List.sublistView(
        await _assets.load('$directory/$file'),
      );
    } catch (_) {
      _index = null;
      return null;
    }
  }

  Future<Map<String, dynamic>> _load() async {
    final index = jsonDecode(await _assets.loadString('$directory/index.json'));
    return (index as Map<String, dynamic>)['phrases'] as Map<String, dynamic>;
  }
}
