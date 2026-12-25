import 'package:flutter/material.dart';
import 'package:logger/logger.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/services/api_exception.dart';
import '../../../data/services/auth/mobile_auth_service.dart';
import '../../../data/services/db/local_auth_exception.dart';
import '../../../shared/widgets/widgets.dart';
import '../../updates/widgets/apk_update_notice.dart';
import '../widgets/auth_card.dart';
import '../widgets/auth_form_message.dart';
import '../widgets/auth_header.dart';
import '../widgets/auth_layout.dart';

/// Pantalla de inicio de sesión para docentes, familias y tutores.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SlowServerHint<LoginScreen> {
  final _logger = Logger();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_isLoading) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    watchSlowServer();

    try {
      final profile = await MobileAuthService().login(
        _usernameController.text.trim(),
        _passwordController.text,
      );
      if (mounted) {
        Navigator.of(
          context,
        ).pushReplacementNamed(AppRoutes.home, arguments: profile.id);
      }
    } on LocalAuthException catch (e) {
      if (mounted) setState(() => _errorMessage = e.message);
    } on ApiException catch (e) {
      if (mounted) setState(() => _errorMessage = e.message);
    } catch (e) {
      _logger.e('Error en login: $e');
      if (mounted) {
        setState(
          () => _errorMessage = 'Error al iniciar sesión. Intenta de nuevo.',
        );
      }
    } finally {
      stopWatchingSlowServer();
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _goToRegister() => Navigator.of(context).pushNamed(AppRoutes.register);

  void _goToForgotPassword() =>
      Navigator.of(context).pushNamed(AppRoutes.forgotPassword);

  void _goToStudent() => Navigator.of(
    context,
  ).pushNamedAndRemoveUntil(AppRoutes.student, (_) => false);

  @override
  Widget build(BuildContext context) {
    final compactHeader = MediaQuery.sizeOf(context).height < 460;
    return AppScaffold(
      body: AuthLayout(
        branding: FadeSlideIn(
          offset: const Offset(-16, 0),
          child: AuthHeader(compact: compactHeader),
        ),
        form: FadeSlideIn(
          delay: AppMotion.fast,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ApkUpdateNotice(),
              AuthCard(
                title: 'Inicia Sesión',
                icon: null,
                child: _LoginForm(
                  formKey: _formKey,
                  usernameController: _usernameController,
                  passwordController: _passwordController,
                  isLoading: _isLoading,
                  errorMessage: _errorMessage,
                  waitMessage: serverIsSlow ? SlowServerHint.message : null,
                  onSubmit: _login,
                  onForgotPassword: _goToForgotPassword,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              // Las otras dos entradas, en una sola fila.
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Soy estudiante',
                      icon: Icons.child_care_rounded,
                      variant: AppButtonVariant.secondary,
                      expanded: true,
                      onPressed: _isLoading ? null : _goToStudent,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: AppButton.outline(
                      label: 'Crear cuenta',
                      icon: Icons.person_add_alt_1_rounded,
                      expanded: true,
                      onPressed: _isLoading ? null : _goToRegister,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              const _ClinicalNote(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Nota breve de transparencia visible antes de entrar.
class _ClinicalNote extends StatelessWidget {
  const _ClinicalNote();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.verified_user_outlined,
          size: 16,
          color: colors.textSecondary,
        ),
        const SizedBox(width: AppSpacing.xs + 2),
        Flexible(
          child: Text(
            'El cribado es orientativo y no sustituye un diagnóstico.',
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: colors.textSecondary),
          ),
        ),
      ],
    );
  }
}

/// Formulario de credenciales: campos, mensaje de error y CTA.
class _LoginForm extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final TextEditingController usernameController;
  final TextEditingController passwordController;
  final bool isLoading;
  final String? errorMessage;

  /// Aviso mientras el servidor tarda en responder.
  final String? waitMessage;
  final VoidCallback onSubmit;
  final VoidCallback onForgotPassword;

  const _LoginForm({
    required this.formKey,
    required this.usernameController,
    required this.passwordController,
    required this.isLoading,
    required this.errorMessage,
    required this.waitMessage,
    required this.onSubmit,
    required this.onForgotPassword,
  });

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            controller: usernameController,
            enabled: !isLoading,
            label: 'Usuario',
            autocorrect: false,
            autofillHints: const [AutofillHints.username],
            hint: 'Ingresa tu usuario',
            prefixIcon: Icons.person_outline,
            textInputAction: TextInputAction.next,
            validator: (value) {
              if (value?.isEmpty ?? true) {
                return 'El usuario es requerido';
              }
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            controller: passwordController,
            enabled: !isLoading,
            label: 'Contraseña',
            autofillHints: const [AutofillHints.password],
            hint: 'Ingresa tu contraseña',
            prefixIcon: Icons.lock_outline,
            obscure: true,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => onSubmit(),
            validator: (value) {
              if (value?.isEmpty ?? true) {
                return 'La contraseña es requerida';
              }
              return null;
            },
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: isLoading ? null : onForgotPassword,
              child: const Text('¿Olvidaste tu contraseña?'),
            ),
          ),
          AuthFormMessage(message: errorMessage),
          AuthFormMessage(message: waitMessage, type: StatusBannerType.info),
          AppButton.primary(
            label: isLoading ? 'Iniciando...' : 'Iniciar Sesión',
            icon: Icons.login_rounded,
            isLoading: isLoading,
            expanded: true,
            size: AppButtonSize.large,
            onPressed: isLoading ? null : onSubmit,
          ),
        ],
      ),
    );
  }
}
