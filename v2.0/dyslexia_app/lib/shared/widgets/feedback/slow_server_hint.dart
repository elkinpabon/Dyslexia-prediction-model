import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../../core/constants/app_constants.dart';

/// Avisa cuando una petición tarda porque el servidor estaba en reposo.
///
/// Sin el aviso, medio minuto de espera parece un fallo y el usuario cierra
/// la app justo antes de que el servidor responda.
mixin SlowServerHint<T extends StatefulWidget> on State<T> {
  static const String message =
      'El servidor se está iniciando. Puede tardar hasta un minuto.';

  Timer? _slowTimer;

  /// `true` mientras la petición en curso lleva demasiado tiempo.
  bool serverIsSlow = false;

  /// Llamar al empezar la petición.
  void watchSlowServer() {
    _slowTimer?.cancel();
    serverIsSlow = false;
    _slowTimer = Timer(AppConstants.slowServerNotice, () {
      if (mounted) setState(() => serverIsSlow = true);
    });
  }

  /// Llamar al terminar la petición, haya ido bien o mal.
  void stopWatchingSlowServer() {
    _slowTimer?.cancel();
    _slowTimer = null;
    if (!serverIsSlow) return;
    if (mounted) {
      setState(() => serverIsSlow = false);
    } else {
      serverIsSlow = false;
    }
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    super.dispose();
  }
}
