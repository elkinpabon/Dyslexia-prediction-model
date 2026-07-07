import 'dart:convert';

import 'package:logger/logger.dart';

import '../../models/screening_progress.dart';
import 'storage_service.dart';

/// Persistencia del test de cribado en curso (reanudación).
///
/// Solo existe un progreso a la vez (el test es una sesión guiada). El
/// progreso caduca a las 24 horas: mezclar tareas de días distintos
/// comprometería la validez de la medición.
class ScreeningProgressService {
  static const String _key = 'screening_progress';
  static const Duration maxAge = Duration(hours: 24);

  final _logger = Logger();
  final StorageService _storage;

  ScreeningProgressService({StorageService? storage})
      : _storage = storage ?? StorageService();

  Future<void> save(ScreeningProgress progress) async {
    try {
      await _storage.prefs.setString(_key, jsonEncode(progress.toJson()));
    } catch (e) {
      _logger.e('Error guardando progreso del cribado: $e');
    }
  }

  /// Progreso reanudable para [childId], o null si no hay, es de otro
  /// niño o ya caducó (en cuyo caso se elimina).
  Future<ScreeningProgress?> loadFor({required String childId}) async {
    try {
      final raw = _storage.prefs.getString(_key);
      if (raw == null) return null;

      final progress = ScreeningProgress.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );

      if (progress.childId != childId) return null;
      if (progress.isExpired(maxAge) || progress.rounds.isEmpty) {
        await clear();
        return null;
      }
      return progress;
    } catch (e) {
      _logger.e('Error leyendo progreso del cribado: $e');
      await clear();
      return null;
    }
  }

  Future<void> clear() async {
    try {
      await _storage.prefs.remove(_key);
    } catch (e) {
      _logger.e('Error limpiando progreso del cribado: $e');
    }
  }
}
