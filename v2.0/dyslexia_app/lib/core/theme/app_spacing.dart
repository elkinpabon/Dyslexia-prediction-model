import 'package:flutter/material.dart';

/// Escala de espaciado (base 4). Usar SIEMPRE estos tokens, nunca números
/// mágicos, para mantener ritmo visual consistente en toda la app.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
  static const double huge = 48;

  /// Padding estándar de pantalla (tablets en horizontal).
  static const EdgeInsets screen = EdgeInsets.symmetric(
    horizontal: xxl,
    vertical: lg,
  );
  static const EdgeInsets card = EdgeInsets.all(xl);
}

/// Radios de borde.
abstract final class AppRadius {
  static const double sm = 10;
  static const double md = 14;
  static const double lg = 20;
  static const double xl = 28;
  static const double pill = 999;

  static final BorderRadius smAll = BorderRadius.circular(sm);
  static final BorderRadius mdAll = BorderRadius.circular(md);
  static final BorderRadius lgAll = BorderRadius.circular(lg);
  static final BorderRadius xlAll = BorderRadius.circular(xl);
  static final BorderRadius pillAll = BorderRadius.circular(pill);
}

/// Sombras suaves (elevación por niveles, no elevation de Material).
abstract final class AppShadows {
  /// Elevación sutil para cards en reposo.
  static List<BoxShadow> low(Color tint) => [
    BoxShadow(
      color: tint.withValues(alpha: 0.08),
      blurRadius: 12,
      offset: const Offset(0, 4),
    ),
  ];

  /// Elevación media para elementos interactivos destacados.
  static List<BoxShadow> medium(Color tint) => [
    BoxShadow(
      color: tint.withValues(alpha: 0.18),
      blurRadius: 18,
      offset: const Offset(0, 8),
    ),
  ];

  /// Elevación alta para héroes/CTAs con color propio.
  static List<BoxShadow> high(Color tint) => [
    BoxShadow(
      color: tint.withValues(alpha: 0.32),
      blurRadius: 24,
      offset: const Offset(0, 10),
    ),
  ];
}

/// Tamaño de pantalla disponible.
extension AppScreenSize on BuildContext {
  /// Celular en horizontal: pantalla ancha pero muy baja. La app solo
  /// funciona en horizontal, así que aquí el alto es el recurso escaso.
  bool get isCompactLandscape {
    final size = MediaQuery.sizeOf(this);
    return size.height < 520 && size.width >= 520;
  }
}
