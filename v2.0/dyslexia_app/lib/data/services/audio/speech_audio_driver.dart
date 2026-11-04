import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as paths;
import 'package:path_provider/path_provider.dart';

/// Adaptador nativo inyectable: la lógica de concurrencia no depende del plugin.
abstract class SpeechAudioDriver {
  Stream<void> get completed;
  Future<void> configure();
  Future<void> load(Uint8List bytes);
  Future<void> resume();
  Future<void> stop();
  Future<void> dispose();
}

class NativeSpeechAudioDriver implements SpeechAudioDriver {
  AudioPlayer? _player;
  Future<Directory>? _directory;
  final _paths = Expando<String>();
  bool _configured = false;
  AudioPlayer get _audio => _player ??= AudioPlayer();

  @override
  Stream<void> get completed => _audio.onPlayerComplete;

  @override
  Future<void> configure() async {
    if (_configured) return;
    await _audio.setPlayerMode(PlayerMode.mediaPlayer);
    await _audio.setAudioContext(
      AudioContext(
        android: const AudioContextAndroid(
          contentType: AndroidContentType.speech,
          usageType: AndroidUsageType.media,
          audioFocus: AndroidAudioFocus.gainTransient,
        ),
      ),
    );
    await _audio.setReleaseMode(ReleaseMode.stop);
    _configured = true;
  }

  Future<String> _file(Uint8List bytes, String extension) async {
    final previous = _paths[bytes];
    if (previous != null && await File(previous).exists()) return previous;
    _directory ??= getTemporaryDirectory().then(
      (directory) => Directory(
        paths.join(directory.path, 'instruction-voice'),
      ).create(recursive: true),
    );
    final directory = await _directory!;
    final digest = sha256.convert(bytes).toString();
    final file = File(paths.join(directory.path, '$digest.$extension'));
    if (!await file.exists() || await file.length() != bytes.length) {
      final temporary = File(
        '${file.path}.${DateTime.now().microsecondsSinceEpoch}.tmp',
      );
      try {
        await temporary.writeAsBytes(bytes);
        await temporary.rename(file.path);
      } finally {
        if (await temporary.exists()) await temporary.delete();
      }
    }
    await file.setLastModified(DateTime.now());
    _paths[bytes] = file.path;
    final files = await directory
        .list()
        .where(
          (entry) =>
              entry is File &&
              RegExp(
                r'^[a-f0-9]{64}\.(wav|mp3)$',
              ).hasMatch(paths.basename(entry.path)),
        )
        .cast<File>()
        .toList();
    if (files.isNotEmpty) {
      final dated = await Future.wait(
        files.map((entry) async => (entry, await entry.stat())),
      );
      dated.sort((a, b) => a.$2.modified.compareTo(b.$2.modified));
      var total = dated.fold<int>(0, (size, entry) => size + entry.$2.size);
      var count = dated.length;
      for (final entry in dated) {
        if (count <= 128 && total <= 64 * 1024 * 1024) break;
        if (entry.$1.path != file.path) {
          try {
            await entry.$1.delete();
            total -= entry.$2.size;
            count--;
          } on FileSystemException {
            /* Limpieza best effort. */
          }
        }
      }
    }
    return file.path;
  }

  @override
  Future<void> load(Uint8List bytes) async {
    final wav =
        bytes.length >= 12 &&
        bytes[0] == 82 &&
        bytes[1] == 73 &&
        bytes[2] == 70 &&
        bytes[3] == 70;
    if (!kIsWeb) {
      try {
        final file = await _file(bytes, wav ? 'wav' : 'mp3');
        // Se pasa una ruta, no megabytes por el canal de plataforma en cada toque.
        await _audio.setSource(
          DeviceFileSource(file, mimeType: wav ? 'audio/wav' : 'audio/mpeg'),
        );
        return;
      } on FileSystemException {
        _directory = null; // Reintentar si luego se libera espacio.
      }
    }
    await _audio.setSource(
      BytesSource(bytes, mimeType: wav ? 'audio/wav' : 'audio/mpeg'),
    );
  }

  @override
  Future<void> resume() async {
    await _audio.setVolume(0.70);
    await _audio.resume();
  }
  @override
  Future<void> stop() async {
    final player = _player;
    if (player == null) return;
    if (player.state == PlayerState.playing) await player.pause();
    if (player.state == PlayerState.paused ||
        player.state == PlayerState.completed) {
      await player.stop();
    }
  }

  @override
  Future<void> dispose() async {
    await _player?.dispose();
    _player = null;
    _configured = false;
  }
}
