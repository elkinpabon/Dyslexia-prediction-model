import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';

/// Mensaje inline del formulario (error/éxito) con entrada y salida animadas.
///
/// Cuando [message] es null colapsa a cero altura con [AnimatedSize].
class AuthFormMessage extends StatelessWidget {
  final String? message;
  final StatusBannerType type;

  const AuthFormMessage({
    super.key,
    required this.message,
    this.type = StatusBannerType.error,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: AppMotion.base,
      curve: AppMotion.standard,
      alignment: Alignment.topCenter,
      child: message == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xl),
              child: StatusBanner(type: type, message: message!),
            ),
    );
  }
}
