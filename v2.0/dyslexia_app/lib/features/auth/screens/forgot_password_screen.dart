import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/services/api_exception.dart';
import '../../../data/services/auth/mobile_auth_service.dart';
import '../../../shared/widgets/widgets.dart';
import '../widgets/auth_card.dart';
import '../widgets/auth_form_message.dart';
import '../widgets/auth_header.dart';
import '../widgets/auth_layout.dart';

/// Recuperación centralizada: el correo por sí solo no autoriza un cambio.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});
  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _token = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _loading = false;
  bool _codeRequested = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _token.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    if (_loading) return;
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await MobileAuthService().requestPasswordReset(_email.text);
      if (mounted) {
        setState(() => _codeRequested = true);
        AppSnackbar.info(
          context,
          'Si el correo está registrado, recibirás un código de recuperación.',
        );
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'No se pudo solicitar el código. Inténtalo de nuevo.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _reset() async {
    if (_loading || !_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await MobileAuthService().resetPassword(_token.text, _password.text);
      if (mounted) {
        AppSnackbar.success(
          context,
          'Contraseña restablecida. Inicia sesión de nuevo.',
        );
        Navigator.pop(context);
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _error = 'No se pudo cambiar la contraseña. Inténtalo de nuevo.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => AppScaffold(
    body: AuthLayout(
      branding: const AuthHeader(),
      form: AuthCard(
        title: 'Recuperar contraseña',
        subtitle: _codeRequested
            ? 'Pega el código que recibiste por correo'
            : 'Recibe un código en tu correo registrado',
        icon: Icons.lock_reset_rounded,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!_codeRequested) ...[
                AppTextField(
                  controller: _email,
                  label: 'Correo electrónico',
                  prefixIcon: Icons.email_outlined,
                  autocorrect: false,
                  enabled: !_loading,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  onSubmitted: (_) => _sendCode(),
                  validator: (value) {
                    final email = value?.trim() ?? '';
                    return email.runes.length <= 254 &&
                            RegExp(r'^[^\s@]+@[^\s@]+$').hasMatch(email)
                        ? null
                        : 'Ingresa tu correo registrado.';
                  },
                ),
                const SizedBox(height: AppSpacing.xl),
                AppButton.primary(
                  label: 'Enviar código',
                  icon: Icons.mail_outline_rounded,
                  isLoading: _loading,
                  expanded: true,
                  onPressed: _loading ? null : _sendCode,
                ),
                TextButton(
                  onPressed: _loading
                      ? null
                      : () => setState(() => _codeRequested = true),
                  child: const Text('Ya tengo un código'),
                ),
              ] else ...[
                AppTextField(
                  controller: _token,
                  label: 'Código de recuperación',
                  prefixIcon: Icons.key_rounded,
                  autocorrect: false,
                  enabled: !_loading,
                  validator: (value) => (value?.trim().isEmpty ?? true)
                      ? 'Pega el código recibido.'
                      : null,
                ),
                const SizedBox(height: AppSpacing.lg),
                AppTextField(
                  controller: _password,
                  label: 'Nueva contraseña',
                  prefixIcon: Icons.lock_outline,
                  obscure: true,
                  enabled: !_loading,
                  autofillHints: const [AutofillHints.newPassword],
                  validator: (value) =>
                      value == null || value.length < 8 || value.length > 256
                      ? 'Usa entre 8 y 256 caracteres.'
                      : null,
                ),
                const SizedBox(height: AppSpacing.lg),
                AppTextField(
                  controller: _confirm,
                  label: 'Confirmar contraseña',
                  prefixIcon: Icons.lock_outline,
                  obscure: true,
                  enabled: !_loading,
                  onSubmitted: (_) => _reset(),
                  validator: (value) => value != _password.text
                      ? 'Las contraseñas no coinciden.'
                      : null,
                ),
                const SizedBox(height: AppSpacing.xl),
                AppButton.primary(
                  label: 'Restablecer contraseña',
                  icon: Icons.lock_reset_rounded,
                  isLoading: _loading,
                  expanded: true,
                  onPressed: _loading ? null : _reset,
                ),
                TextButton(
                  onPressed: _loading
                      ? null
                      : () => setState(() => _codeRequested = false),
                  child: const Text('Solicitar otro código'),
                ),
              ],
              AuthFormMessage(message: _error),
              const SizedBox(height: AppSpacing.lg),
              AppButton.outline(
                label: 'Volver al inicio de sesión',
                expanded: true,
                onPressed: _loading ? null : () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
