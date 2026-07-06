import 'package:flutter/animation.dart';

/// Lenguaje de motion de la app: duraciones y curvas únicas.
///
/// Reglas:
/// - Micro-feedback (tap, hover, switch): [fast] + [standard].
/// - Aparición de contenido / cambios de estado: [base] + [standard].
/// - Transiciones de pantalla y modales: [slow] + [emphasized].
/// - Celebraciones infantiles (acierto, estrella): [playful] como curva.
abstract final class AppMotion {
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration base = Duration(milliseconds: 250);
  static const Duration slow = Duration(milliseconds: 400);
  static const Duration page = Duration(milliseconds: 350);

  static const Curve standard = Curves.easeOutCubic;
  static const Curve emphasized = Curves.easeInOutCubic;
  static const Curve playful = Curves.easeOutBack;

  /// Retardo incremental para listas con entrada escalonada.
  static Duration stagger(int index) => Duration(milliseconds: 60 * index);
}
