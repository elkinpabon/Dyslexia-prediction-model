import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/child_profile.dart';
import '../../../data/services/api_service.dart';
import '../../../data/services/auth/account_repository.dart';
import '../../../data/services/auth/mobile_auth_service.dart';
import '../../../data/services/audio/audio_service.dart';
import '../../../data/services/db/database_service.dart';
import '../../../data/services/db/storage_service.dart';
import '../../../data/services/screening_evaluation_service.dart';
import '../../../shared/widgets/widgets.dart';
import '../../games/screens/games_menu_screen.dart';
import '../../screening/screens/screening_loading_screen.dart';
import '../widgets/child_selector_dialog.dart';
import '../widgets/connection_banner.dart';
import '../widgets/home_header.dart';
import '../widgets/main_menu_card.dart';

/// Pantalla principal: estado de conexión, selección de niño y accesos
/// al test de cribado y a los juegos educativos.
class HomeScreen extends StatefulWidget {
  final String? userId;

  const HomeScreen({super.key, this.userId});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isConnected = false;
  bool _isCheckingConnection = true;
  final _db = DatabaseService();
  final _storage = StorageService();
  List<ChildProfile> _children = [];
  ChildProfile? _selectedChild;
  bool _loggingOut = false;

  Future<void> _logout() async {
    if (_loggingOut) return;
    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Cerrar sesión',
      message: '¿Deseas salir de tu cuenta? Tus perfiles e historial se conservarán.',
      confirmLabel: 'Cerrar sesión',
      icon: Icons.logout_rounded,
    );
    if (!confirmed || !mounted || _loggingOut) return;
    setState(() => _loggingOut = true);
    try {
      await AudioService().stopSpeaking();
      await MobileAuthService().logout();
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
    } catch (_) {
      if (mounted) AppSnackbar.error(context, 'No se pudo cerrar la sesión. Inténtalo de nuevo.');
    } finally {
      if (mounted) setState(() => _loggingOut = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _checkConnection();
    _loadChildren();
  }

  /// Comprueba la salud del backend (modelo de predicción).
  Future<void> _checkConnection() async {
    setState(() => _isCheckingConnection = true);
    final apiService = context.read<ApiService>();
    final connected = await apiService.checkHealth();
    if (!mounted) return;
    setState(() {
      _isConnected = connected;
      _isCheckingConnection = false;
    });
    if (connected) {
      try {
        await AccountRepository().synchronize();
        await _loadChildren();
        final warning = AccountRepository().lastSyncWarning;
        if (warning != null && mounted) AppSnackbar.warning(context, warning);
      } on ApiException catch (error) {
        if (mounted) AppSnackbar.warning(context, error.message);
      }
      await _recoverPendingScreenings(apiService);
    }
  }

  /// Re-evalúa los cribados que quedaron guardados offline (el backend no
  /// estaba disponible al terminar el test). Corre en segundo plano cada
  /// vez que se confirma la conexión.
  Future<void> _recoverPendingScreenings(ApiService apiService) async {
    try {
      final recovered = await ScreeningEvaluationService(
        apiService: apiService,
      ).recoverPending(userId: widget.userId);

      if (recovered > 0 && mounted) {
        AppSnackbar.success(
          context,
          recovered == 1
              ? 'Se evaluó un test de cribado que estaba pendiente'
              : 'Se evaluaron $recovered tests de cribado pendientes',
        );
      }
    } catch (_) {
      // Silencioso: los pendientes se reintentarán en la próxima conexión.
    }
  }

  /// Carga los niños del tutor y restaura el seleccionado desde prefs.
  Future<void> _loadChildren() async {
    if (widget.userId == null) return;

    try {
      // Asegurar que StorageService esté inicializado.
      await _storage.initialize();

      _children = await _db.getChildrenByTutor(widget.userId!);

      // Restaurar el niño seleccionado guardado o seleccionar el primero.
      final savedChildId = _storage.prefs.getString(
        AppConstants.keySelectedChildId,
      );
      if (savedChildId != null && _children.isNotEmpty) {
        try {
          _selectedChild = _children.firstWhere(
            (child) => child.id == savedChildId,
          );
        } catch (_) {
          // Si no se encuentra el niño guardado, seleccionar el primero.
          _selectedChild = _children.first;
          await _storage.prefs.setString(
            AppConstants.keySelectedChildId,
            _selectedChild!.id,
          );
        }
      } else if (_children.isNotEmpty) {
        _selectedChild = _children.first;
        await _storage.prefs.setString(
          AppConstants.keySelectedChildId,
          _selectedChild!.id,
        );
      } else {
        _selectedChild = null;
      }

      if (mounted) setState(() {});
    } catch (_) {
      // Manejar error silenciosamente.
      if (mounted) setState(() {});
    }
  }

  /// Abre el diálogo de selección de niño y persiste la elección.
  Future<void> _selectChild() async {
    if (_children.isEmpty) {
      AppSnackbar.warning(context, 'Primero debes crear un perfil de niño');
      return;
    }

    final selected = await showChildSelectorDialog(
      context,
      children: _children,
      selectedChildId: _selectedChild?.id,
    );

    if (selected != null) {
      setState(() => _selectedChild = selected);
      await _storage.prefs.setString(
        AppConstants.keySelectedChildId,
        selected.id,
      );
      if (mounted) {
        AppSnackbar.success(context, 'Niño seleccionado: ${selected.name}');
      }
    }
  }

  /// Navega a la gestión de perfiles y recarga los niños al volver.
  void _openProfiles() {
    if (widget.userId == null) {
      AppSnackbar.error(context, 'Error: No se encontró el ID de usuario');
      return;
    }
    Navigator.pushNamed(
      context,
      AppRoutes.childProfile,
      arguments: widget.userId,
    ).then((_) => _loadChildren());
  }

  /// Validación estricta antes de cualquier actividad: debe haber niños
  /// creados Y uno seleccionado. Si no, diálogo que lleva a perfiles.
  void _checkChildProfileBeforeActivity(VoidCallback onProceed) {
    if (_children.isEmpty || _selectedChild == null) {
      showAppDialog(
        context: context,
        dismissible: false, // No permitir cerrar tocando fuera.
        builder: (dialogContext) => AppDialog(
          icon: Icons.warning_amber_rounded,
          iconColor: AppColors.warning,
          title: 'Perfil de Niño Requerido',
          message: _children.isEmpty
              ? 'No tienes ningún perfil de niño creado.\n\nDebes crear al '
                    'menos un perfil de niño antes de iniciar cualquier '
                    'actividad. Los resultados se guardarán en el perfil del '
                    'niño seleccionado.'
              : 'No hay ningún niño seleccionado.\n\nDebes seleccionar un '
                    'perfil de niño antes de iniciar las actividades.',
          actions: [
            AppButton.outline(
              label: 'Cancelar',
              onPressed: () => Navigator.pop(dialogContext),
            ),
            AppButton(
              label: 'Ir a Perfiles',
              onPressed: () {
                Navigator.pop(dialogContext);
                _openProfiles();
              },
            ),
          ],
        ),
      );
      return; // Importante: detener ejecución aquí.
    }

    onProceed();
  }

  void _startScreening() {
    _checkChildProfileBeforeActivity(() {
      if (!_isConnected) {
        AppSnackbar.error(
          context,
          'Servidor no disponible. Verifica la conexión.',
        );
        return;
      }
      context.pushScreen(
        ScreeningTestLoadingScreen(
          userId: widget.userId!,
          childId: _selectedChild!.id,
        ),
      );
    });
  }

  void _openGames() {
    _checkChildProfileBeforeActivity(() {
      context.pushScreen(
        GamesMenuScreen(userId: widget.userId!, childId: _selectedChild!.id),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      body: Padding(
        padding: AppSpacing.screen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FadeSlideIn(
              child: HomeHeader(
                selectedChild: _selectedChild,
                hasChildren: _children.isNotEmpty,
                onSelectChild: _selectChild,
                onOpenProfiles: _openProfiles,
                onLogout: _loggingOut ? null : _logout,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            FadeSlideIn.staggered(
              index: 1,
              child: ConnectionBanner(
                isChecking: _isCheckingConnection,
                isConnected: _isConnected,
                onRetry: _checkConnection,
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Expanded(
              child: _MainMenu(
                onScreening: _startScreening,
                onGames: _openGames,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Las dos tarjetas principales, lado a lado en landscape y apiladas
/// si el ancho no alcanza.
class _MainMenu extends StatelessWidget {
  final VoidCallback onScreening;
  final VoidCallback onGames;

  const _MainMenu({required this.onScreening, required this.onGames});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final screeningCard = MainMenuCard(
      title: 'Test de Cribado',
      subtitle: '32 mini-tareas • ~15 minutos',
      description: 'Detección temprana de dislexia con ayuda de la IA',
      icon: Icons.assignment_turned_in_rounded,
      gradient: AppColors.screeningGradient,
      shadowColor: AppColors.screening,
      actionLabel: 'Comenzar test',
      onTap: onScreening,
    );

    final gamesCard = MainMenuCard(
      title: 'Juegos Educativos',
      subtitle: '5 actividades interactivas',
      description: 'Practica letras, sonidos y palabras jugando',
      icon: Icons.sports_esports_rounded,
      gradient: AppColors.gamesGradient,
      shadowColor: AppColors.info,
      actionLabel: 'A jugar',
      onTap: onGames,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '¿Qué quieres hacer hoy?',
          style: theme.textTheme.headlineSmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.xl),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final sideBySide = constraints.maxWidth >= 640;
              if (sideBySide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: FadeSlideIn.staggered(
                        index: 2,
                        child: screeningCard,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xl),
                    Expanded(
                      child: FadeSlideIn.staggered(index: 3, child: gamesCard),
                    ),
                  ],
                );
              }
              // Fallback vertical (p. ej. ventana estrecha): altura fija
              // por tarjeta para conservar la composición del contenido.
              const cardHeight = 220.0;
              return ListView(
                children: [
                  FadeSlideIn.staggered(
                    index: 2,
                    child: SizedBox(height: cardHeight, child: screeningCard),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  FadeSlideIn.staggered(
                    index: 3,
                    child: SizedBox(height: cardHeight, child: gamesCard),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
