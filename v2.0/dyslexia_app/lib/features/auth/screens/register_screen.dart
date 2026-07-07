import 'package:flutter/material.dart';
import 'package:logger/logger.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/services/api_service.dart';
import '../../../data/services/db/database_service.dart';
import '../../../data/services/db/storage_service.dart';
import '../../../shared/widgets/widgets.dart';
import '../widgets/auth_card.dart';
import '../widgets/auth_form_message.dart';
import '../widgets/auth_header.dart';
import '../widgets/auth_layout.dart';
import '../widgets/auth_link_row.dart';

/// Pantalla de registro de cuenta para padres/tutores.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _logger = Logger();
  final _nameController = TextEditingController();
  final _ageController = TextEditingController();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _isLoading = false;
  String? _errorMessage;
  String? _successMessage;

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
    if (!_formKey.currentState!.validate()) return;

    if (_passwordController.text != _confirmPasswordController.text) {
      setState(() => _errorMessage = 'Las contraseñas no coinciden');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final db = DatabaseService();

      // Verificar si el usuario ya existe
      final existingUser = await db.getUserByUsername(
        _usernameController.text.trim(),
      );
      if (existingUser != null) {
        if (mounted) {
          setState(() {
            _isLoading = false;
            _errorMessage = 'El usuario ya está registrado';
          });
        }
        return;
      }

      // Registrar nuevo usuario
      final newUser = await db.registerUser(
        username: _usernameController.text.trim(),
        password: _passwordController.text,
        email: _emailController.text.trim(),
        fullName: _nameController.text.trim(),
        age: int.parse(_ageController.text),
      );

      if (newUser != null) {
        if (mounted) {
          setState(() {
            _successMessage = '¡Registro exitoso! Redirigiendo a login...';
          });

          // Guardar perfil en StorageService
          final storage = StorageService();
          await storage.saveUserProfile(newUser);

          // Sincronizar usuario al backend
          try {
            final apiService = ApiService();
            final syncSuccess = await apiService.syncUserToBackend(
              userId: newUser.id,
              userName: newUser.name,
              age: newUser.age,
            );
            if (syncSuccess) {
              _logger.i('Usuario sincronizado al backend exitosamente');
            } else {
              _logger.w(
                'No se pudo sincronizar usuario al backend (modo offline permitido)',
              );
            }
          } catch (e) {
            _logger.e('Error sincronizando usuario: $e');
          }

          await Future.delayed(const Duration(seconds: 2));

          if (mounted) {
            Navigator.of(context).pushReplacementNamed(AppRoutes.login);
          }
        }
      } else {
        if (mounted) {
          setState(
            () => _errorMessage =
                'Error al crear la cuenta. Intenta con otros datos.',
          );
        }
      }
    } catch (e) {
      _logger.e('Error en registro: $e');
      if (mounted) {
        setState(
          () => _errorMessage = 'Error al registrarse. Intenta de nuevo.',
        );
      }
    } finally {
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
                title: 'Crear Cuenta',
                subtitle:
                    'Datos del Tutor/Padre — completa todos los campos para crear tu cuenta',
                child: _RegisterForm(
                  formKey: _formKey,
                  nameController: _nameController,
                  ageController: _ageController,
                  usernameController: _usernameController,
                  emailController: _emailController,
                  passwordController: _passwordController,
                  confirmPasswordController: _confirmPasswordController,
                  isLoading: _isLoading,
                  errorMessage: _errorMessage,
                  successMessage: _successMessage,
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
  final String? errorMessage;
  final String? successMessage;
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
    required this.errorMessage,
    required this.successMessage,
    required this.onSubmit,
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
            controller: nameController,
            enabled: !isLoading,
            label: 'Nombre Completo',
            hint: 'Tu nombre completo',
            prefixIcon: Icons.person_outline,
            textInputAction: TextInputAction.next,
            textCapitalization: TextCapitalization.words,
            validator: (value) {
              if (value?.isEmpty ?? true) {
                return 'El nombre es requerido';
              }
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          AppTextField(
            controller: ageController,
            enabled: !isLoading,
            label: 'Edad',
            hint: 'Tu edad',
            prefixIcon: Icons.cake_outlined,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            validator: (value) {
              if (value?.isEmpty ?? true) {
                return 'La edad es requerida';
              }
              final age = int.tryParse(value!);
              if (age == null || age < 1 || age > 120) {
                return 'Ingresa una edad válida (1-120)';
              }
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          AppTextField(
            controller: usernameController,
            enabled: !isLoading,
            label: 'Usuario',
            hint: 'Elige un usuario único',
            prefixIcon: Icons.account_circle_outlined,
            textInputAction: TextInputAction.next,
            validator: (value) {
              if (value?.isEmpty ?? true) {
                return 'El usuario es requerido';
              }
              if (value!.length < 3) {
                return 'El usuario debe tener al menos 3 caracteres';
              }
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          AppTextField(
            controller: emailController,
            enabled: !isLoading,
            label: 'Email',
            hint: 'tu@email.com',
            prefixIcon: Icons.email_outlined,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            validator: (value) {
              if (value?.isEmpty ?? true) {
                return 'El email es requerido';
              }
              final emailPattern =
                  RegExp(r'^[\w.+-]+@[\w-]+(\.[\w-]+)+$');
              if (!emailPattern.hasMatch(value!.trim())) {
                return 'Ingresa un email válido (ej: nombre@dominio.com)';
              }
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          AppTextField(
            controller: passwordController,
            enabled: !isLoading,
            label: 'Contraseña',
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
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.xxl),
          AuthFormMessage(message: errorMessage),
          AuthFormMessage(
            message: successMessage,
            type: StatusBannerType.success,
          ),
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
