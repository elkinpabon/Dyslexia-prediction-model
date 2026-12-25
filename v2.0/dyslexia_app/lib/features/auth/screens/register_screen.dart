import 'package:flutter/material.dart';
import 'package:logger/logger.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/services/api_service.dart';
import '../../../data/services/auth/mobile_auth_service.dart';
import '../../../shared/widgets/widgets.dart';
import '../widgets/auth_card.dart';
import '../widgets/auth_form_message.dart';
import '../widgets/auth_header.dart';
import '../widgets/auth_layout.dart';
import '../widgets/auth_link_row.dart';
import 'terms_screen.dart';

/// Pantalla de registro de cuenta para padres/tutores.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen>
    with SlowServerHint<RegisterScreen> {
  final _logger = Logger();
  final _nameController = TextEditingController();
  final _ageController = TextEditingController();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _isLoading = false;
  bool _isTeacher = false;
  String? _errorMessage;

  /// Tras un envío fallido, los errores se corrigen en vivo.
  bool _submitted = false;

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (_isLoading) return;
    if (!_formKey.currentState!.validate()) {
      setState(() {
        _submitted = true;
        _errorMessage = 'Revisa los campos marcados antes de continuar.';
      });
      return;
    }
    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    watchSlowServer();

    try {
      final newUser = await MobileAuthService().register(
        username: _usernameController.text.trim(),
        password: _passwordController.text,
        email: _emailController.text.trim(),
        name: _nameController.text.trim(),
        age: int.parse(_ageController.text.trim()),
        isTeacher: _isTeacher,
      );

      if (mounted) {
        // El inicio pasa a ser la única pantalla: si quedara el login
        // debajo, «Volver al inicio» o el botón atrás llevarían a él.
        Navigator.of(context).pushNamedAndRemoveUntil(
          AppRoutes.home,
          (_) => false,
          arguments: newUser.id,
        );
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _errorMessage = e.message);
    } catch (e) {
      _logger.e('Error en registro: $e');
      if (mounted) {
        setState(
          () => _errorMessage = 'Error al registrarse. Intenta de nuevo.',
        );
      }
    } finally {
      stopWatchingSlowServer();
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _goToLogin() =>
      Navigator.of(context).pushReplacementNamed(AppRoutes.login);

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      body: AuthLayout(
        branding: const FadeSlideIn(
          offset: Offset(-16, 0),
          child: AuthHeader(compact: true),
        ),
        form: FadeSlideIn(
          delay: AppMotion.fast,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AuthCard(
                title: 'Crear cuenta',
                subtitle: 'Cuenta para docentes y responsables adultos',
                icon: Icons.person_add_alt_1_rounded,
                child: _RegisterForm(
                  formKey: _formKey,
                  nameController: _nameController,
                  ageController: _ageController,
                  usernameController: _usernameController,
                  emailController: _emailController,
                  passwordController: _passwordController,
                  confirmPasswordController: _confirmPasswordController,
                  isLoading: _isLoading,
                  validateLive: _submitted,
                  isTeacher: _isTeacher,
                  onRoleChanged: (value) => setState(() => _isTeacher = value),
                  errorMessage: serverIsSlow
                      ? SlowServerHint.message
                      : _errorMessage,
                  messageType: serverIsSlow
                      ? StatusBannerType.info
                      : StatusBannerType.error,
                  onSubmit: _register,
                ),
              ),
              const SizedBox(height: AppSpacing.xxl),
              AuthLinkRow(
                question: '¿Ya tienes cuenta?',
                actionLabel: 'Inicia sesión aquí',
                onTap: _isLoading ? null : _goToLogin,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Formulario de registro: datos personales, credenciales, mensajes y CTA.
class _RegisterForm extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final TextEditingController nameController;
  final TextEditingController ageController;
  final TextEditingController usernameController;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final TextEditingController confirmPasswordController;
  final bool isLoading;

  /// `true` después del primer envío fallido.
  final bool validateLive;
  final bool isTeacher;
  final ValueChanged<bool> onRoleChanged;
  final String? errorMessage;
  final StatusBannerType messageType;
  final VoidCallback onSubmit;

  const _RegisterForm({
    required this.formKey,
    required this.nameController,
    required this.ageController,
    required this.usernameController,
    required this.emailController,
    required this.passwordController,
    required this.confirmPasswordController,
    required this.isLoading,
    required this.validateLive,
    required this.isTeacher,
    required this.onRoleChanged,
    required this.errorMessage,
    required this.messageType,
    required this.onSubmit,
  });

  /// Cada campo avisa de su error al salir de él, no mientras se escribe
  /// ni por tocar otro campo.
  static const _onLeave = AutovalidateMode.onUnfocus;

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      autovalidateMode: validateLive
          ? AutovalidateMode.onUserInteraction
          : AutovalidateMode.disabled,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Soy profesor/a'),
            subtitle: const Text(
              'Actívalo para crear aulas. En familia no es necesario.',
            ),
            value: isTeacher,
            onChanged: isLoading ? null : onRoleChanged,
          ),
          AppTextField(
            controller: nameController,
            enabled: !isLoading,
            autovalidateMode: _onLeave,
            label: 'Nombre Completo',
            hint: 'Tu nombre completo',
            prefixIcon: Icons.person_outline,
            textInputAction: TextInputAction.next,
            textCapitalization: TextCapitalization.words,
            validator: (value) {
              final length = value?.trim().runes.length ?? 0;
              if (length == 0) {
                return 'El nombre es requerido';
              }
              if (length > 100) return 'Usa como máximo 100 caracteres';
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          AppTextField(
            controller: ageController,
            enabled: !isLoading,
            autovalidateMode: _onLeave,
            label: 'Edad',
            hint: 'Tu edad',
            prefixIcon: Icons.cake_outlined,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            validator: (value) {
              if (value?.isEmpty ?? true) {
                return 'La edad es requerida';
              }
              final age = int.tryParse(value!.trim());
              if (age == null || age < 18 || age > 120) {
                return 'Ingresa tu edad en años (18 a 120)';
              }
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          AppTextField(
            controller: usernameController,
            enabled: !isLoading,
            autovalidateMode: _onLeave,
            label: 'Usuario',
            autocorrect: false,
            autofillHints: const [AutofillHints.newUsername],
            hint: 'Elige un usuario único',
            prefixIcon: Icons.account_circle_outlined,
            textInputAction: TextInputAction.next,
            validator: (value) {
              final length = value?.trim().runes.length ?? 0;
              if (length < 3 || length > 64) {
                return 'Usa entre 3 y 64 caracteres';
              }
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          AppTextField(
            controller: emailController,
            enabled: !isLoading,
            autovalidateMode: _onLeave,
            label: 'Email',
            autocorrect: false,
            autofillHints: const [AutofillHints.email],
            hint: 'tu@email.com',
            prefixIcon: Icons.email_outlined,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            validator: (value) {
              if (value?.isEmpty ?? true) {
                return 'El email es requerido';
              }
              final emailPattern = RegExp(r'^[\w.+-]+@[\w-]+(\.[\w-]+)+$');
              if (value!.trim().runes.length > 254 ||
                  !emailPattern.hasMatch(value.trim())) {
                return 'Ingresa un email válido (ej: nombre@dominio.com)';
              }
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          AppTextField(
            controller: passwordController,
            enabled: !isLoading,
            autovalidateMode: _onLeave,
            label: 'Contraseña',
            autofillHints: const [AutofillHints.newPassword],
            hint: 'Mínimo 8 caracteres, con letras y números',
            prefixIcon: Icons.lock_outline,
            obscure: true,
            textInputAction: TextInputAction.next,
            validator: (value) {
              if (value?.isEmpty ?? true) {
                return 'La contraseña es requerida';
              }
              if (value!.length < 8) {
                return 'La contraseña debe tener al menos 8 caracteres';
              }
              if (value.runes.length > 256) {
                return 'Usa como máximo 256 caracteres';
              }
              if (!value.contains(RegExp(r'[A-Za-z]')) ||
                  !value.contains(RegExp(r'[0-9]'))) {
                return 'Debe combinar letras y números';
              }
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          AppTextField(
            controller: confirmPasswordController,
            enabled: !isLoading,
            autovalidateMode: _onLeave,
            label: 'Confirmar Contraseña',
            hint: 'Repite tu contraseña',
            prefixIcon: Icons.lock_outline,
            obscure: true,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => onSubmit(),
            validator: (value) {
              if (value?.isEmpty ?? true) {
                return 'Confirma tu contraseña';
              }
              return value == passwordController.text
                  ? null
                  : 'Las contraseñas no coinciden';
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    'Condiciones de uso y datos',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  // Sin campo activo, el teclado no reaparece al volver y
                  // la casilla de aceptación queda a la vista.
                  onPressed: isLoading
                      ? null
                      : () {
                          FocusManager.instance.primaryFocus?.unfocus();
                          context.pushScreen(const TermsScreen());
                        },
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, AppSpacing.huge),
                  ),
                  icon: const Icon(Icons.description_outlined),
                  label: const Text('Leer términos y condiciones'),
                ),
                const SizedBox(height: AppSpacing.sm),
                FormField<bool>(
                  initialValue: false,
                  validator: (accepted) => accepted == true
                      ? null
                      : 'Acepta los términos para crear tu cuenta.',
                  builder: (field) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        title: const Text(
                          'He leído y acepto los términos y condiciones',
                        ),
                        value: field.value ?? false,
                        onChanged: isLoading
                            ? null
                            : (accepted) {
                                FocusManager.instance.primaryFocus?.unfocus();
                                field.didChange(accepted);
                              },
                      ),
                      if (field.hasError)
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            field.errorText!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xxl),
          AuthFormMessage(message: errorMessage, type: messageType),
          AppButton.primary(
            label: isLoading ? 'Registrando...' : 'Crear Cuenta',
            icon: Icons.app_registration,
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
