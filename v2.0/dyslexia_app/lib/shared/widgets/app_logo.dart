import 'package:flutter/material.dart';

/// Logo de la app: el mismo del icono instalado y del panel web.
class AppLogo extends StatelessWidget {
  final double size;

  const AppLogo({super.key, this.size = 96});

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/logo.png',
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
      semanticLabel: 'DyslexiaApp',
    );
  }
}
