import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:logger/logger.dart';

import '../../models/screening_progress.dart';
import 'storage_service.dart';

/// Persistencia del test de cribado en curso (reanudación).
///
/// El progreso de cada perfil caduca a las 24 horas.
class ScreeningProgressService {
  static const String _legacyKey = 'screening_progress';
  static const Duration maxAge = Duration(hours: 24);
  static final _changes = ValueNotifier(0);
  static Listenable get changes => _changes;

  final _logger = Logger();
  final StorageService _storage;

  ScreeningProgressService({StorageService? storage})
    : _storage = storage ?? StorageService();

  String _prefix(String userId) =>
      '$_legacyKey/${Uri.encodeComponent(userId)}/';

  String _key(String userId, String childId) =>
      '${_prefix(userId)}${Uri.encodeComponent(childId)}';

  Future<void> save(ScreeningProgress progress) async {
    try {
      final saved = await _storage.prefs.setString(
        _key(progress.userId, progress.childId),
        jsonEncode(progress.toJson()),
      );
      if (saved) _changes.value++;
    } catch (e) {
      _logger.e('Error guardando progreso del cribado: $e');
    }
  }

  /// Progreso reanudable para [childId], o null si no hay, es de otro
  /// niño o ya caducó (en cuyo caso se elimina).
  Future<ScreeningProgress?> loadFor({
    required String userId,
    required String childId,
  }) async {
    final key = _key(userId, childId);
    try {
      final raw =
          _storage.prefs.getString(key) ?? _storage.prefs.getString(_legacyKey);
      if (raw == null) return null;

      final progress = ScreeningProgress.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );

      if (progress.userId != userId || progress.childId != childId) return null;
      if (progress.isExpired(maxAge) ||
          progress.nextTask != progress.rounds.length ||
          progress.elapsedSeconds < 0) {
        await clearFor(userId: userId, childId: childId);
        return null;
      }
      return progress;
    } catch (e) {
      _logger.e('Error leyendo progreso del cribado: $e');
      await clearFor(userId: userId, childId: childId);
      return null;
    }
  }

  Future<void> clearFor({required String userId, String? childId}) async {
    try {
      final prefs = _storage.prefs;
      if (childId == null) {
        for (final key in prefs.getKeys().where(
          (key) => key.startsWith(_prefix(userId)),
        )) {
          await prefs.remove(key);
        }
      } else {
        await prefs.remove(_key(userId, childId));
      }
      final legacy = prefs.getString(_legacyKey);
      if (legacy != null) {
        final data = jsonDecode(legacy);
        if (data is Map &&
            data['userId'] == userId &&
            (childId == null || data['childId'] == childId)) {
          await prefs.remove(_legacyKey);
        }
      }
      _changes.value++;
    } catch (e) {
      _logger.e('Error limpiando progreso del cribado: $e');
    }
  }
}
