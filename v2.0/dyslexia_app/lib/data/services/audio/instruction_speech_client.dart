import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../../core/constants/app_constants.dart';
import '../api_exception.dart';
import '../auth/mobile_api_client.dart';
import '../auth/student_session_client.dart';
import 'bundled_voice.dart';

/// Entrega la frase grabada en la app o, si es de dictado, la pide al backend.
/// Ninguna credencial de ElevenLabs llega a Flutter.
class InstructionSpeechClient {
  InstructionSpeechClient({
    http.Client? client,
    MobileApiClient? authenticatedClient,
  }) : _client = client,
       _authenticatedClient = authenticatedClient;

  final http.Client? _client;
  final MobileApiClient? _authenticatedClient;
  final _cache = <String, (Uint8List, DateTime)>{};
  final Map<String, Future<Uint8List>> _pending = {};
  int _cacheBytes = 0;
  static const _maximumBytes = 16 * 1024 * 1024;

  Future<Uint8List> synthesize(String text, {required double speed}) async {
    text = text.trim();
    if (text.isEmpty || !speed.isFinite) {
      throw const ApiException('La instrucción de voz no es válida.');
    }
    if (_client == null && _authenticatedClient == null) {
      final recorded = await BundledVoice.instance.find(text);
      if (recorded != null) return recorded;
    }
    speed = double.parse(speed.toStringAsFixed(2));
    final student = StudentSessionClient.shared;
    final studentToken = _client == null && _authenticatedClient == null
        ? student.token
        : null;
    if (_client == null && studentToken == null) {
      await (_authenticatedClient ?? MobileApiClient()).initialize();
    }
    final scope = _client != null
        ? 'injected-client'
        : studentToken ?? (_authenticatedClient ?? MobileApiClient()).userId;
    final key = jsonEncode([scope, text, speed]);
    final cached = _cache.remove(key);
    if (cached != null) {
      if (DateTime.now().difference(cached.$2) < const Duration(minutes: 5)) {
        _cache[key] = cached;
        return cached.$1;
      }
      _cacheBytes -= cached.$1.length;
    }
    final previous = _pending[key];
    if (previous != null) return previous;
    final work = _download(text, speed: speed, student: studentToken != null);
    _pending[key] = work;
    try {
      final bytes = await work;
      if (bytes.length <= _maximumBytes) {
        _cache[key] = (bytes, DateTime.now());
        _cacheBytes += bytes.length;
        while (_cache.length > 64 || _cacheBytes > _maximumBytes) {
          _cacheBytes -= _cache.remove(_cache.keys.first)!.$1.length;
        }
      }
      return bytes;
    } finally {
      if (identical(_pending[key], work)) _pending.remove(key);
    }
  }

  Future<Uint8List> _download(
    String text, {
    required double speed,
    required bool student,
  }) async {
    final body = {'text': text, 'speed': speed};
    final response =
        await (student
                ? StudentSessionClient.shared.request(
                    'POST',
                    '/speech/synthesize',
                    data: body,
                  )
                : _client == null
                ? (_authenticatedClient ?? MobileApiClient()).request(
                    'POST',
                    '/speech/synthesize',
                    data: body,
                  )
                : _client.post(
                    Uri.parse('${AppConstants.apiBaseUrl}/speech/synthesize'),
                    headers: {
                      'Content-Type': 'application/json',
                      'X-Api-Key': AppConstants.apiKey,
                    },
                    body: jsonEncode(body),
                  ))
            .timeout(const Duration(seconds: 35));

    final mime = (response.headers['content-type'] ?? '')
        .split(';')
        .first
        .trim();
    if (response.statusCode != 200 ||
        !{'audio/wav', 'audio/x-wav', 'audio/mpeg'}.contains(mime) ||
        response.bodyBytes.isEmpty) {
      String message =
          'No se pudo obtener la voz de instrucciones. Comprueba la conexión y reintenta.';
      try {
        final error = jsonDecode(response.body);
        if (error is Map && error['message'] is String) {
          message = error['message'] as String;
        }
      } on FormatException {
        // Una respuesta HTML o binaria no es un mensaje apto para la interfaz.
      }
      throw ApiException(message, statusCode: response.statusCode);
    }
    if (mime == 'audio/wav' || mime == 'audio/x-wav') {
      final bytes = response.bodyBytes;
      if (bytes.length < 44 ||
          String.fromCharCodes(bytes.take(4)) != 'RIFF' ||
          String.fromCharCodes(bytes.sublist(8, 12)) != 'WAVE' ||
          ByteData.sublistView(bytes).getUint32(4, Endian.little) + 8 !=
              bytes.length) {
        throw const ApiException(
          'El audio llegó incompleto. Vuelve a pulsar Escuchar.',
        );
      }
    }
    return response.bodyBytes;
  }
}
