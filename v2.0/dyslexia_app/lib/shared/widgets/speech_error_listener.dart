import 'package:flutter/material.dart';

import '../../data/services/audio/audio_service.dart';

/// Presenta el motivo del fallo de voz también en la interfaz, no solo en logs.
class SpeechErrorListener extends StatefulWidget {
  final Widget child;
  final GlobalKey<ScaffoldMessengerState> messengerKey;

  const SpeechErrorListener({
    super.key,
    required this.child,
    required this.messengerKey,
  });

  @override
  State<SpeechErrorListener> createState() => _SpeechErrorListenerState();
}

class _SpeechErrorListenerState extends State<SpeechErrorListener> {
  @override
  void initState() {
    super.initState();
    AudioService.lastError.addListener(_showError);
  }

  void _showError() {
    final message = AudioService.lastError.value;
    if (message == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final messenger = widget.messengerKey.currentState;
      messenger?.hideCurrentSnackBar();
      messenger?.showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 10),
          showCloseIcon: true,
        ),
      );
    });
  }

  @override
  void dispose() {
    AudioService.lastError.removeListener(_showError);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
