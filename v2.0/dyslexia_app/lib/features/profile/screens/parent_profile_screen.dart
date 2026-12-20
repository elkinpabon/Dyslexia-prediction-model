import 'package:flutter/material.dart';
import 'package:logger/logger.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/user_profile.dart';
import '../../../data/services/db/storage_service.dart';
import '../../../data/services/auth/mobile_auth_service.dart';
import '../../../data/services/api_exception.dart';
import '../../../shared/widgets/widgets.dart';
import '../../auth/screens/terms_screen.dart';
import '../widgets/profile_header.dart';

/// Pantalla del perfil del padre/tutor.
class ParentProfileScreen extends StatefulWidget {
  const ParentProfileScreen({super.key});

  @override
  State<ParentProfileScreen> createState() => _ParentProfileScreenState();
}

class _ParentProfileScreenState extends State<ParentProfileScreen> {
  final _logger = Logger();
  final _storageService = StorageService();

  final _nameController = TextEditingController();
  final _ageController = TextEditingController();
  final _emailController = TextEditingController();

  UserProfile? _userProfile;
  bool _isLoading = true;
  bool _isEditing = false;
  bool _saving = false;
  bool _deleting = false;

  @override
  void initState() {
    super.initState();
    _loadUserProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _loadUserProfile() async {
    try {
      setState(() => _isLoading = true);

      // Obtener perfil del usuario actualmente logueado.
      final profile = _storageService.getUserProfile();

      if (profile != null) {
        setState(() {
          _userProfile = profile;
          _nameController.text = profile.name;
          _ageController.text = profile.age.toString();
          _emailController.text = profile.email ?? '';
        });
        _logger.i('Perfil de padre cargado: ${profile.name}');
      } else {
        _logger.w('No hay perfil de usuario cargado');
      }
    } catch (e) {
      _logger.e('Error cargando perfil: $e');
      if (mounted) AppSnackbar.error(context, 'Error al cargar el perfil');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _updateProfile() async {
    if (_saving) return;
    final name = _nameController.text.trim();
    final age = int.tryParse(_ageController.text.trim());
    if (name.isEmpty || name.runes.length > 100) {
      AppSnackbar.error(context, 'Ingresa un nombre de hasta 100 caracteres.');
      return;
    }
    if (age == null || age < 18 || age > 120) {
      AppSnackbar.error(context, 'Ingresa tu edad en años (18 a 120).');
      return;
    }
    setState(() => _saving = true);
    try {
      final updatedProfile = await MobileAuthService().updateProfile(name, age);
      if (!mounted) return;
      setState(() {
        _userProfile = updatedProfile;
        _isEditing = false;
      });
      AppSnackbar.success(context, 'Perfil actualizado correctamente');
    } catch (e) {
      _logger.e('Error actualizando perfil: $e');
      if (mounted) {
        AppSnackbar.error(
          context,
          e is ApiException ? e.message : 'Error al actualizar el perfil',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _cancelEditing() {
    setState(() {
      _isEditing = false;
      // Restaurar valores originales.
      _nameController.text = _userProfile?.name ?? '';
      _ageController.text = _userProfile?.age.toString() ?? '';
    });
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Cerrar sesión',
      message: '¿Estás seguro de que deseas cerrar sesión?',
      confirmLabel: 'Cerrar sesión',
      icon: Icons.logout_rounded,
      destructive: true,
    );
    if (confirmed && mounted) _logout();
  }

  Future<void> _logout() async {
    // Cerrar sesión de verdad: eliminar el perfil guardado y la selección
    // de niño (si no, el auto-login volvería a entrar solo).
    try {
      await MobileAuthService().logout();
    } catch (_) {
      if (mounted) {
        AppSnackbar.error(
          context,
          'No se pudo cerrar sesión. Inténtalo de nuevo.',
        );
      }
      return;
    }
    if (!mounted) return;
    AppSnackbar.info(context, 'Sesión cerrada');
    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
  }

  /// Derecho al olvido: elimina la cuenta del tutor con todos los perfiles
  /// de niños, resultados y cribados pendientes. Irreversible.
  Future<void> _confirmDeleteAccount() async {
    final profile = _userProfile;
    if (profile == null || _deleting) return;

    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Eliminar cuenta',
      message:
          'Se eliminarán PERMANENTEMENTE tu cuenta, los perfiles de '
          'los niños y sus resultados del servidor y de este dispositivo. Esta '
          'acción no se puede deshacer.\n\n¿Deseas continuar?',
      confirmLabel: 'Eliminar todo',
      cancelLabel: 'Cancelar',
      icon: Icons.delete_forever_rounded,
      destructive: true,
    );
    if (!confirmed || !mounted || _deleting) return;

    _deleting = true;
    try {
      await MobileAuthService().deleteAccount();
    } catch (error) {
      if (mounted) {
        AppSnackbar.error(
          context,
          error is ApiException
              ? error.message
              : 'No se pudo eliminar la cuenta. Inténtalo de nuevo.',
        );
      }
      return;
    } finally {
      _deleting = false;
    }
    if (!mounted) return;

    AppSnackbar.info(context, 'Cuenta y datos eliminados');
    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays == 0) {
      return 'Hoy';
    } else if (difference.inDays == 1) {
      return 'Ayer';
    } else if (difference.inDays < 7) {
      return 'Hace ${difference.inDays} días';
    } else if (difference.inDays < 30) {
      final weeks = (difference.inDays / 7).floor();
      return 'Hace $weeks ${weeks == 1 ? 'semana' : 'semanas'}';
    } else {
      return '${date.day}/${date.month}/${date.year}';
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ScreenHeader(
            title: 'Mi perfil',
            trailing: _userProfile == null ? null : _buildHeaderActions(),
          ),
          Expanded(child: _buildContent()),
        ],
      ),
    );
  }

  Widget _buildHeaderActions() {
    if (!_isEditing) {
      return AppButton.outline(
        label: 'Editar',
        icon: Icons.edit_rounded,
        onPressed: () => setState(() => _isEditing = true),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppButton.ghost(
          label: 'Cancelar',
          icon: Icons.close_rounded,
          onPressed: _saving ? null : _cancelEditing,
        ),
        const SizedBox(width: AppSpacing.md),
        AppButton(
          label: 'Guardar',
          icon: Icons.check_rounded,
          isLoading: _saving,
          onPressed: _updateProfile,
        ),
      ],
    );
  }

  Widget _buildContent() {
    if (_isLoading) {
      return const SkeletonList(itemCount: 3);
    }
    if (_userProfile == null) {
      return const EmptyState(
        icon: Icons.person_outline_rounded,
        title: 'No hay perfil cargado',
        message: 'Por favor inicia sesión para ver tu perfil',
      );
    }
    return _buildProfile();
  }

  Widget _buildProfile() {
    final theme = Theme.of(context);
    final profile = _userProfile!;

    return SingleChildScrollView(
      padding: AppSpacing.screen,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FadeSlideIn(
                child: ProfileHeader(name: profile.name, showName: !_isEditing),
              ),
              const SizedBox(height: AppSpacing.xxxl),
              FadeSlideIn.staggered(
                index: 1,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Información personal',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    AppTextField(
                      controller: _nameController,
                      label: 'Nombre completo',
                      prefixIcon: Icons.person_rounded,
                      enabled: _isEditing && !_saving,
                      textCapitalization: TextCapitalization.words,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    AppTextField(
                      controller: _ageController,
                      label: 'Edad',
                      prefixIcon: Icons.calendar_today_rounded,
                      enabled: _isEditing && !_saving,
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    AppTextField(
                      controller: _emailController,
                      label: 'Correo electrónico',
                      prefixIcon: Icons.email_rounded,
                      enabled: false,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xxxl),
              FadeSlideIn.staggered(
                index: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Estadísticas',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    ProfileStatCard(
                      title: 'Actividades completadas',
                      value: profile.totalActivitiesCompleted.toString(),
                      icon: Icons.check_circle_outline_rounded,
                      color: AppColors.success,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    ProfileStatCard(
                      title: 'Miembro desde',
                      value: _formatDate(profile.createdAt),
                      icon: Icons.calendar_month_rounded,
                      color: AppColors.info,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xxxl),
              FadeSlideIn.staggered(
                index: 3,
                child: AppCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.md,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: AppRadius.mdAll,
                        ),
                        child: const Icon(
                          Icons.contrast_rounded,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Tema de la app',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'Cambia entre claro y oscuro cuando quieras',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: context.colors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      const ThemeToggleButton(),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xxl),
              FadeSlideIn.staggered(
                index: 4,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppButton.outline(
                      label: 'Acerca de esta app',
                      icon: Icons.info_outline_rounded,
                      expanded: true,
                      onPressed: () =>
                          Navigator.of(context).pushNamed(AppRoutes.about),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppButton.outline(
                      label: 'Términos y condiciones',
                      icon: Icons.description_outlined,
                      expanded: true,
                      onPressed: () => context.pushScreen(const TermsScreen()),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppButton(
                      label: 'Cerrar sesión',
                      icon: Icons.logout_rounded,
                      variant: AppButtonVariant.danger,
                      expanded: true,
                      onPressed: _confirmLogout,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppButton.ghost(
                      label: 'Eliminar mi cuenta y todos los datos',
                      icon: Icons.delete_forever_rounded,
                      expanded: true,
                      onPressed: _confirmDeleteAccount,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xxl),
            ],
          ),
        ),
      ),
    );
  }
}
