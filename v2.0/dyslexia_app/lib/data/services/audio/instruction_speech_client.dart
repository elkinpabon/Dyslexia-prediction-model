import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../../core/constants/app_constants.dart';
import '../api_service.dart';

/// Solicita audio al backend: ninguna credencial de ElevenLabs llega a Flutter.
class InstructionSpeechClient {
  InstructionSpeechClient({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;

  Future<Uint8List> synthesize(String text, {required double speed}) async {
    final response = await _client
        .post(
          Uri.parse('${AppConstants.apiBaseUrl}/speech/synthesize'),
          headers: {
            'Content-Type': 'application/json',
            'X-Api-Key': AppConstants.apiKey,
          },
          body: jsonEncode({'text': text, 'speed': speed}),
        )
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
    return response.bodyBytes;
  }
}
