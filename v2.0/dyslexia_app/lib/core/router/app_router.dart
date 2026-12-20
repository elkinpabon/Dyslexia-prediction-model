import 'package:flutter/material.dart';

import '../theme/app_motion.dart';

/// Nombres de rutas de la app (evita strings mágicos dispersos).
abstract final class AppRoutes {
  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';
  static const String home = '/home';
  static const String parentProfile = '/parent-profile';
  static const String childProfile = '/child-profile';
  static const String about = '/about';
  static const String settings = '/settings';
  static const String teacherProfile = '/perfil-docente';
  static const String student = '/estudiante';
  static const String learning = '/seguimiento';
}

/// Transición estándar de pantalla: fade + slide sutil hacia arriba.
///
/// Ligera (no reconstruye el árbol en cada frame más allá de la
/// FadeTransition/SlideTransition) y consistente con [AppMotion].
class AppPageRoute<T> extends PageRouteBuilder<T> {
  AppPageRoute({required WidgetBuilder builder, super.settings})
    : super(
        transitionDuration: AppMotion.page,
        reverseTransitionDuration: AppMotion.base,
        pageBuilder: (context, _, __) => builder(context),
        transitionsBuilder: (context, animation, _, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: AppMotion.emphasized,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.03),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      );
}

/// Helper de navegación con la transición estándar.
extension AppNavigation on BuildContext {
  Future<T?> pushScreen<T>(Widget screen) =>
      Navigator.of(this).push<T>(AppPageRoute(builder: (_) => screen));

  Future<T?> replaceScreen<T>(Widget screen) => Navigator.of(
    this,
  ).pushReplacement<T, void>(AppPageRoute(builder: (_) => screen));
}
