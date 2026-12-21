import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/round_data.dart';

class PracticeProgress {
  final String attemptId;
  final String activityId;
  final List<RoundData> rounds;
  final int elapsedSeconds;
  final DateTime savedAt;

  PracticeProgress({
    required this.attemptId,
    required this.activityId,
    required List<RoundData> rounds,
    required this.elapsedSeconds,
    required this.savedAt,
  }) : rounds = List.unmodifiable(rounds);

  factory PracticeProgress.fromJson(Map<String, dynamic> json) {
    final progress = PracticeProgress(
      attemptId: json['attemptId'] as String,
      activityId: json['activityId'] as String,
      rounds: (json['rounds'] as List)
          .map((round) => RoundData.fromJson(round as Map<String, dynamic>))
          .toList(),
      elapsedSeconds: json['elapsedSeconds'] as int,
      savedAt: DateTime.parse(json['savedAt'] as String),
    );
    if (progress.attemptId.isEmpty ||
        progress.elapsedSeconds < 0 ||
        progress.rounds.indexed.any(
          (entry) => entry.$2.roundNumber != entry.$1 + 1,
        )) {
      throw const FormatException('Avance de práctica inválido.');
    }
    return progress;
  }

  Map<String, dynamic> toJson() => {
    'attemptId': attemptId,
    'activityId': activityId,
    'rounds': rounds.map((round) => round.toJson()).toList(),
    'elapsedSeconds': elapsedSeconds,
    'savedAt': savedAt.toIso8601String(),
  };
}

/// Una partida pendiente por cuenta, perfil y juego, en este dispositivo.
class PracticeProgressService {
  const PracticeProgressService();

  static final _changes = ValueNotifier(0);
  static Listenable get changes => _changes;

  String _prefix(String userId, [String? childId]) {
    final owner = 'practice_progress/${Uri.encodeComponent(userId)}/';
    return childId == null ? owner : '$owner${Uri.encodeComponent(childId)}/';
  }

  PracticeProgress? _read(SharedPreferences prefs, String key) {
    final raw = prefs.getString(key);
    if (raw == null) return null;
    try {
      final progress = PracticeProgress.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
      return key.endsWith('/${Uri.encodeComponent(progress.activityId)}')
          ? progress
          : null;
    } on Object {
      return null;
    }
  }

  Future<List<PracticeProgress>> listFor(String userId, String childId) async {
    final prefs = await SharedPreferences.getInstance();
    final prefix = _prefix(userId, childId);
    return [
      for (final key in prefs.getKeys().where((key) => key.startsWith(prefix)))
        if (_read(prefs, key) case final progress?) progress,
    ]..sort((a, b) => b.savedAt.compareTo(a.savedAt));
  }

  Future<void> save(
    String userId,
    String childId,
    PracticeProgress progress,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final key =
        '${_prefix(userId, childId)}${Uri.encodeComponent(progress.activityId)}';
    if (!await prefs.setString(key, jsonEncode(progress.toJson()))) {
      throw StateError('No se pudo guardar el avance.');
    }
  }

  Future<void> finish(
    String userId,
    String childId,
    String activityId,
    String attemptId,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '${_prefix(userId, childId)}${Uri.encodeComponent(activityId)}';
    if (_read(prefs, key)?.attemptId == attemptId && await prefs.remove(key)) {
      _changes.value++;
    }
  }

  Future<void> clearFor(String userId, {String? childId}) async {
    final prefs = await SharedPreferences.getInstance();
    final prefix = _prefix(userId, childId);
    for (final key in prefs.getKeys().where((key) => key.startsWith(prefix))) {
      await prefs.remove(key);
    }
    _changes.value++;
  }
}
