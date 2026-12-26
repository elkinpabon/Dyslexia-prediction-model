import 'package:flutter/material.dart';

import '../../../../shared/widgets/widgets.dart';

/// Consigna de cada fase del juego de memoria, en boca de Lumi.
class MemoryPhaseBanner extends StatelessWidget {
  final String text;
  final MascotMood mood;

  const MemoryPhaseBanner({super.key, required this.text, required this.mood});

  @override
  Widget build(BuildContext context) => LumiSays(text: text, mood: mood);
}
