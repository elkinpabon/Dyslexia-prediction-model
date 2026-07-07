import 'package:flutter/material.dart';
import 'package:logger/logger.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/services/db/database_service.dart';
import '../../../shared/widgets/widgets.dart';
import '../widgets/auth_card.dart';
import '../widgets/auth_form_message.dart';
import '../widgets/auth_header.dart';
import '../widgets/auth_layout.dart';

/// Restablecimiento de contraseña.
///
/// Las cuentas son 100% locales (no hay servidor de correo): el email
/// registrado al crear la cuenta actúa como factor de verificación. Si
/// usuario y email coinciden, se permite definir una contraseña nueva
/// (se almacena con PBKDF2, igual que en el registro).
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _logger = Logger();
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _resetPassword() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final success = await DatabaseService().resetPassword(
        username: _usernameController.text.trim(),
        email: _emailController.text.trim(),
        newPassword: _passwordController.text,
      );

      if (!mounted) return;
      if (success) {
        AppSnackbar.success(
          context,
          'Contraseña restablecida. Ya puedes iniciar sesión.',
        );
        Navigator.of(context).pop();
      } else {
        setState(() {
          _errorMessage =
              'El usuario y el email no coinciden con ninguna cuenta.';
        });
      }
    } catch (e) {
      _logger.e('Error restableciendo contraseña: $e');
      if (mounted) {
        setState(() {
          _errorMessage = 'Ocurrió un error. Intenta de nuevo.';
        });
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String? _validatePassword(String? value) {
    if (value?.isEmpty ?? true) return 'La contraseña es requerida';
    if (value!.length < 8) return 'Debe tener al menos 8 caracteres';
    if (!value.contains(RegExp(r'[A-Za-z]')) ||
        !value.contains(RegExp(r'[0-9]'))) {
      return 'Debe combinar letras y números';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      body: AuthLayout(
        branding: const FadeSlideIn(
          offset: Offset(-16, 0),
          child: AuthHeader(),
        ),
        form: FadeSlideIn(
          delay: AppMotion.fast,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AuthCard(
                title: 'Recuperar contraseña',
                subtitle:
                    'Verifica tu identidad con el email de tu cuenta',
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppTextField(
                        controller: _usernameController,
                        enabled: !_isLoading,
                        label: 'Usuario',
                        hint: 'Tu nombre de usuario',
                        prefixIcon: Icons.person_outline,
                        textInputAction: TextInputAction.next,
                        validator: (value) => (value?.trim().isEmpty ?? true)
                            ? 'El usuario es requerido'
                            : null,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      AppTextField(
                        controller: _emailController,
                        enabled: !_isLoading,
                        label: 'Email registrado',
                        hint: 'El email con el que te registraste',
                        prefixIcon: Icons.email_outlined,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        validator: (value) => (value?.trim().isEmpty ?? true)
                            ? 'El email es requerido'
                            : null,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      AppTextField(
                        controller: _passwordController,
                        enabled: !_isLoading,
                        label: 'Nueva contraseña',
                        hint: 'Mínimo 8 caracteres, letras y números',
                        prefixIcon: Icons.lock_outline,
                        obscure: true,
                        textInputAction: TextInputAction.next,
                        validator: _validatePassword,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      AppTextField(
                        controller: _confirmController,
                        enabled: !_isLoading,
                        label: 'Confirmar nueva contraseña',
                        hint: 'Repite la nueva contraseña',
                        prefixIcon: Icons.lock_outline,
                        obscure: true,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _resetPassword(),
                        validator: (value) {
                          if (value?.isEmpty ?? true) {
                            return 'Confirma la contraseña';
                          }
                          if (value != _passwordController.text) {
                            return 'Las contraseñas no coinciden';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: AppSpacing.xxl),
                      AuthFormMessage(message: _errorMessage),
                      AppButton.primary(
                        label: _isLoading
                            ? 'Restableciendo...'
                            : 'Restablecer contraseña',
                        icon: Icons.lock_reset_rounded,
                        isLoading: _isLoading,
                        expanded: true,
                        size: AppButtonSize.large,
                        onPressed: _isLoading ? null : _resetPassword,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppButton.outline(
                        label: 'Volver al inicio de sesión',
                        expanded: true,
                        onPressed: _isLoading
                            ? null
                            : () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
