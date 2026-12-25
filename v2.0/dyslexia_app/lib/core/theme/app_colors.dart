import 'package:flutter/material.dart';

/// Paleta de marca de DyslexiaApp.
///
/// Colores pensados para niños: alegres pero con contraste suficiente
/// (fondos cálidos, nada de blancos puros deslumbrantes) y una paleta
/// fija por actividad para que cada juego tenga identidad propia.
abstract final class AppColors {
  // ---- Marca ----
  static const Color primary = Color(0xFF5B5FE9);
  static const Color primaryDark = Color(0xFF4145C9);
  static const Color primaryLight = Color(0xFF8B8EF4);
  static const Color secondary = Color(0xFF00BFA6);
  static const Color secondaryDark = Color(0xFF00997F);
  static const Color accent = Color(0xFFFF7A59);
  static const Color sunny = Color(0xFFFFC857);
  static const Color sky = Color(0xFF5AB8FF);
  static const Color grass = Color(0xFF65D6A6);

  // ---- Semánticos ----
  static const Color success = Color(0xFF2FBF71);
  static const Color warning = Color(0xFFF5A623);
  static const Color error = Color(0xFFE5484D);
  static const Color info = Color(0xFF3B82F6);

  // ---- Neutrales (tema claro) ----
  static const Color backgroundLight = Color(0xFFF6F7FC);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color surfaceAltLight = Color(0xFFEEF0FA);
  static const Color borderLight = Color(0xFFE3E6F2);
  static const Color textPrimaryLight = Color(0xFF1E2340);
  static const Color textSecondaryLight = Color(0xFF5A6081);

  // ---- Neutrales (tema oscuro) ----
  static const Color backgroundDark = Color(0xFF14172A);
  static const Color surfaceDark = Color(0xFF1E2238);
  static const Color surfaceAltDark = Color(0xFF272C47);
  static const Color borderDark = Color(0xFF353B5E);
  static const Color textPrimaryDark = Color(0xFFF0F2FF);
  static const Color textSecondaryDark = Color(0xFFA7ADCE);

  // ---- Identidad por actividad ----
  static const Color activityVisual = Color(0xFF7C5CFC);
  static const Color activitySoundLetter = Color(0xFF3B82F6);
  static const Color activityMemory = Color(0xFFEC5FA1);
  static const Color activityDictation = Color(0xFF00BFA6);
  static const Color activitySpelling = Color(0xFFFF9A3D);
  static const Color screening = Color(0xFFE5566B);

  // ---- Gradientes ----
  static const Gradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF6C70FF), Color(0xFF4145C9)],
  );
  static const Gradient screeningGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF7088), Color(0xFFD93A54)],
  );
  static const Gradient gamesGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF4E9BFF), Color(0xFF2F5FD8)],
  );

  // Tarjetas del menú principal: tonos lo bastante oscuros para que el
  // texto blanco conserve un contraste de al menos 4,5:1.
  static const Gradient menuScreeningGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF5B5FE9), Color(0xFF3A3EB8)],
  );
  static const Gradient menuGamesGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF00856F), Color(0xFF00635A)],
  );

  /// Gradiente estándar (claro → oscuro) derivado de un color base.
  static Gradient gradientOf(Color color) => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [color.withValues(alpha: 0.85), color],
  );
}

/// Tokens semánticos que cambian según brightness (light/dark).
///
/// Se accede vía `context.colors` (ver extensión al final del archivo)
/// para que los widgets nunca tengan que preguntar por el brightness.
@immutable
class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  final Color background;
  final Color surface;
  final Color surfaceAlt;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;

  const AppSemanticColors({
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
  });

  static const light = AppSemanticColors(
    background: AppColors.backgroundLight,
    surface: AppColors.surfaceLight,
    surfaceAlt: AppColors.surfaceAltLight,
    border: AppColors.borderLight,
    textPrimary: AppColors.textPrimaryLight,
    textSecondary: AppColors.textSecondaryLight,
  );

  static const dark = AppSemanticColors(
    background: AppColors.backgroundDark,
    surface: AppColors.surfaceDark,
    surfaceAlt: AppColors.surfaceAltDark,
    border: AppColors.borderDark,
    textPrimary: AppColors.textPrimaryDark,
    textSecondary: AppColors.textSecondaryDark,
  );

  @override
  AppSemanticColors copyWith({
    Color? background,
    Color? surface,
    Color? surfaceAlt,
    Color? border,
    Color? textPrimary,
    Color? textSecondary,
  }) {
    return AppSemanticColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      border: border ?? this.border,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
    );
  }

  @override
  AppSemanticColors lerp(AppSemanticColors? other, double t) {
    if (other == null) return this;
    return AppSemanticColors(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceAlt: Color.lerp(surfaceAlt, other.surfaceAlt, t)!,
      border: Color.lerp(border, other.border, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
    );
  }
}

/// Acceso corto a los tokens semánticos: `context.colors.surface`.
extension AppColorsContext on BuildContext {
  AppSemanticColors get colors =>
      Theme.of(this).extension<AppSemanticColors>() ?? AppSemanticColors.light;
}
