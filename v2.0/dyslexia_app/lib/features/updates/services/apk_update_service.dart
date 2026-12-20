import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../data/services/api_exception.dart';
import '../models/apk_release.dart';

class ApkUpdateService {
  ApkUpdateService({
    http.Client? client,
    Future<Directory> Function()? cacheDirectory,
    Future<int> Function()? installedVersion,
  }) : _client = client ?? http.Client(),
       _cacheDirectory = cacheDirectory ?? getTemporaryDirectory,
       _installedVersion = installedVersion ?? _buildNumber;

  static final shared = ApkUpdateService();
  static const _installer = MethodChannel('dyslexia_app/apk_installer');
  static const _timeout = Duration(seconds: 30);
  static const _headers = {'X-Api-Key': AppConstants.apiKey};
  final http.Client _client;
  final Future<Directory> Function() _cacheDirectory;
  final Future<int> Function() _installedVersion;
  bool _downloading = false;

  static Future<int> _buildNumber() async {
    final package = await PackageInfo.fromPlatform();
    return int.parse(package.buildNumber);
  }

  static Uri _endpoint([String suffix = '']) =>
      Uri.parse('${AppConstants.apiBaseUrl}/app/updates/android$suffix');

  Future<ApkRelease?> check() async {
    final installed = await _installedVersion();
    final response = await _client
        .get(_endpoint(), headers: _headers)
        .timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) {
      throw const ApiException(
        'No se pudo consultar si hay una actualización.',
      );
    }
    final responseJson = jsonDecode(utf8.decode(response.bodyBytes)) as Map;
    final data = responseJson['data'];
    if (responseJson['success'] != true) {
      throw const ApiException(
        'No se pudo consultar si hay una actualización.',
      );
    }
    if (data == null) return null;
    final release = ApkRelease.fromJson(Map<String, dynamic>.from(data as Map));
    return release.versionCode > installed ? release : null;
  }

  Future<File> download(
    ApkRelease release,
    void Function(double) onProgress,
  ) async {
    if (_downloading) {
      throw const ApiException('Ya se está descargando una actualización.');
    }
    _downloading = true;
    try {
      final cache = await _cacheDirectory();
      final dir = await Directory(
        path.join(cache.path, 'updates'),
      ).create(recursive: true);
      final apk = File(
        path.join(dir.path, 'dyslexia-${release.versionCode}.apk'),
      );
      if (await _matchesRelease(apk, release)) {
        onProgress(1);
        return apk;
      }
      if (await apk.exists()) await apk.delete();
      final partial = File('${apk.path}.partial');
      try {
        await _writeDownload(partial, release, onProgress);
        if (!await _matchesRelease(partial, release)) {
          throw const ApiException(
            'No se pudo verificar el archivo. Descárgalo de nuevo.',
          );
        }
        return await partial.rename(apk.path);
      } finally {
        if (await partial.exists()) await partial.delete();
      }
    } on TimeoutException {
      throw const ApiException(
        'La descarga se interrumpió. Comprueba tu conexión.',
      );
    } on http.ClientException {
      throw const ApiException(
        'No se pudo descargar el APK. Comprueba tu conexión.',
      );
    } on FileSystemException {
      throw const ApiException(
        'No se pudo guardar el APK. Comprueba el espacio disponible.',
      );
    } finally {
      _downloading = false;
    }
  }

  Future<void> _writeDownload(
    File partial,
    ApkRelease release,
    void Function(double) onProgress,
  ) async {
    final link =
        http.Request('GET', _endpoint('/${release.versionCode}/download'))
          ..followRedirects = false
          ..headers.addAll(_headers);
    final redirect = await _client.send(link).timeout(_timeout);
    await redirect.stream.drain<void>().timeout(_timeout);
    final target = Uri.tryParse(redirect.headers['location'] ?? '');
    if (redirect.statusCode != 302 ||
        target == null ||
        target.scheme != 'https' ||
        target.host.isEmpty ||
        target.userInfo.isNotEmpty) {
      throw const ApiException(
        'La descarga ya no está disponible. Busca la versión más reciente.',
      );
    }
    // El enlace de Azure ya lleva permiso para leer este blob. No reenviamos
    // las cabeceras de autenticación de la API al dominio de almacenamiento.
    final request = http.Request('GET', target)..followRedirects = false;
    final response = await _client.send(request).timeout(_timeout);
    final length = response.contentLength;
    if (response.statusCode != 200 ||
        (length != null && length != release.byteSize)) {
      await response.stream.drain<void>().timeout(_timeout);
      throw const ApiException('El servidor no pudo entregar un APK completo.');
    }
    final sink = partial.openWrite();
    var written = 0;
    try {
      await sink.addStream(
        response.stream.timeout(_timeout).map((chunk) {
          written += chunk.length;
          if (written > release.byteSize) {
            throw const ApiException(
              'La descarga no coincide con la versión publicada.',
            );
          }
          onProgress(written / release.byteSize);
          return chunk;
        }),
      );
    } finally {
      await sink.close();
    }
  }

  Future<bool> _matchesRelease(File file, ApkRelease release) async {
    if (!await file.exists() || await file.length() != release.byteSize) {
      return false;
    }
    return (await sha256.bind(file.openRead()).first).toString() ==
        release.sha256;
  }

  Future<bool> install(File apk, ApkRelease release) async {
    if (!await _matchesRelease(apk, release)) {
      throw const ApiException(
        'El APK ya no se puede verificar. Descárgalo de nuevo.',
      );
    }
    try {
      final result = await _installer.invokeMethod<bool>('install', {
        'path': apk.path,
        'versionCode': release.versionCode,
      });
      return result == true;
    } on PlatformException catch (error) {
      throw ApiException(
        error.message ?? 'Android no pudo abrir el instalador.',
      );
    }
  }

  Future<bool> canInstall() async {
    try {
      return await _installer.invokeMethod<bool>('canInstall') ?? true;
    } on MissingPluginException {
      return true;
    } on PlatformException catch (error) {
      throw ApiException(
        error.message ?? 'No se pudo comprobar el permiso de instalación.',
      );
    }
  }

  Future<void> openInstallSettings() async {
    try {
      await _installer.invokeMethod<void>('settings');
    } on PlatformException catch (error) {
      throw ApiException(
        error.message ?? 'Android no pudo abrir los ajustes de instalación.',
      );
    }
  }
}
