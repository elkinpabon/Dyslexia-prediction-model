import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/child_profile.dart';
import '../../../data/models/screening_progress.dart';
import '../../../data/services/api_service.dart';
import '../../../data/services/auth/account_repository.dart';
import '../../../data/services/auth/mobile_auth_service.dart';
import '../../../data/services/audio/audio_service.dart';
import '../../../data/services/db/database_service.dart';
import '../../../data/services/db/practice_progress_service.dart';
import '../../../data/services/db/screening_progress_service.dart';
import '../../../data/services/db/storage_service.dart';
import '../../../data/services/screening_evaluation_service.dart';
import '../../../shared/widgets/widgets.dart';
import '../../../shared/widgets/feedback/teacher_help_button.dart';
import '../../games/screens/games_menu_screen.dart';
import '../../games/practice_game.dart';
import '../../games/widgets/recent_activities.dart';
import '../../screening/controllers/screening_test_controller.dart';
import '../../screening/screens/screening_loading_screen.dart';
import '../../screening/screens/screening_test_screen.dart';
import '../../updates/widgets/apk_update_notice.dart';
import '../widgets/child_selector_dialog.dart';
import '../widgets/floating_home_nav.dart';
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
  bool _isCheckingConnection = false;
  bool _syncing = false;
  bool _openingScreening = false;
  bool _loadingChildren = true;
  bool _childrenError = false;
  bool _isTeacher = false;
  final _db = DatabaseService();
  final _storage = StorageService();
  List<ChildProfile> _children = [];
  ChildProfile? _selectedChild;
  String? _recentChildId;
  List<PracticeProgress> _recentPractice = [];
  ScreeningProgress? _recentScreening;
  bool _openingPractice = false;
  int _recentRead = 0;
  bool _loggingOut = false;

  Future<void> _logout() async {
    if (_loggingOut) return;
    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Cerrar sesión',
      message:
          '¿Deseas salir de tu cuenta? Tus perfiles e historial se conservarán.',
      confirmLabel: 'Cerrar sesión',
      icon: Icons.logout_rounded,
    );
    if (!confirmed || !mounted || _loggingOut) return;
    setState(() => _loggingOut = true);
    try {
      await AudioService().stopSpeaking();
      await MobileAuthService().logout();
      if (!mounted) return;
      Navigator.of(
        context,
      ).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
    } catch (_) {
      if (mounted) {
        AppSnackbar.error(
          context,
          'No se pudo cerrar la sesión. Inténtalo de nuevo.',
        );
      }
    } finally {
      if (mounted) setState(() => _loggingOut = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _checkConnection();
    _loadRole();
    _loadChildren();
    ScreeningProgressService.changes.addListener(_loadRecentActivities);
    PracticeProgressService.changes.addListener(_loadRecentActivities);
  }

  @override
  void dispose() {
    ScreeningProgressService.changes.removeListener(_loadRecentActivities);
    PracticeProgressService.changes.removeListener(_loadRecentActivities);
    super.dispose();
  }

  Future<void> _loadRecentActivities() async {
    final userId = widget.userId;
    final childId = _selectedChild?.id;
    if (userId == null || childId == null) return;
    final read = ++_recentRead;
    try {
      final practice = await const PracticeProgressService().listFor(
        userId,
        childId,
      );
      final screening = await ScreeningProgressService().loadFor(
        userId: userId,
        childId: childId,
      );
      if (!mounted || _selectedChild?.id != childId || read != _recentRead) {
        return;
      }
      setState(() {
        _recentChildId = childId;
        _recentPractice = practice;
        _recentScreening = screening;
      });
    } catch (_) {
      if (mounted && _selectedChild?.id == childId && read == _recentRead) {
        setState(() => _recentChildId = null);
      }
    }
  }

  /// Recupera el rol docente guardado en el perfil local para mostrar u
  /// ocultar el acceso «Perfil docente» del menú inferior.
  Future<void> _loadRole() async {
    try {
      await _storage.initialize();
      final teacher = _storage.getUserProfile()?.isTeacher ?? false;
      if (mounted && teacher != _isTeacher) {
        setState(() => _isTeacher = teacher);
      }
    } catch (_) {
      // Sin almacenamiento disponible se mantiene el modo familia.
    }
  }

  /// Comprueba la salud del backend (modelo de predicción).
  Future<void> _checkConnection() async {
    if (_isCheckingConnection) return;
    setState(() => _isCheckingConnection = true);
    final apiService = context.read<ApiService>();
    final connected = await apiService.checkHealth();
    if (!mounted) return;
    setState(() {
      _isConnected = connected;
      _isCheckingConnection = false;
    });
    if (connected && !_syncing && widget.userId != null) {
      _syncing = true;
      try {
        await AccountRepository().synchronize();
        if (!mounted) return;
        await _loadChildren();
        final warning = AccountRepository().lastSyncWarning;
        if (warning != null && mounted) AppSnackbar.warning(context, warning);
      } on ApiException catch (error) {
        if (mounted) AppSnackbar.warning(context, error.message);
      } catch (_) {
        if (mounted) {
          AppSnackbar.warning(
            context,
            'No se pudieron sincronizar los perfiles. Puedes volver a intentarlo desde el estado de conexión.',
          );
        }
      } finally {
        try {
          if (mounted) await _recoverPendingScreenings(apiService);
        } finally {
          _syncing = false;
        }
      }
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
              ? 'Se evaluó una prueba de cribado que estaba pendiente'
              : 'Se evaluaron $recovered pruebas de cribado pendientes',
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

      final children = await _db.getChildrenByTutor(widget.userId!);

      // Restaurar únicamente la selección que hizo el docente.
      final savedChildId = _storage.getSelectedChildId();
      if (!mounted) return;
      setState(() {
        _children = children;
        _selectedChild = children
            .where((child) => child.id == savedChildId)
            .firstOrNull;
        _childrenError = false;
      });
      await _loadRecentActivities();
    } catch (_) {
      if (mounted) setState(() => _childrenError = true);
    } finally {
      if (mounted) setState(() => _loadingChildren = false);
    }
  }

  /// Abre el diálogo de selección de niño y persiste la elección.
  Future<void> _selectChild() async {
    if (_children.isEmpty) {
      _openProfiles();
      return;
    }

    final selected = await showChildSelectorDialog(
      context,
      children: _children,
      selectedChildId: _selectedChild?.id,
    );

    if (selected != null && mounted) {
      setState(() => _selectedChild = selected);
      _loadRecentActivities();
      try {
        await _storage.setSelectedChildId(selected.id);
      } catch (_) {
        if (mounted) {
          AppSnackbar.warning(
            context,
            'La selección solo se conservará mientras tengas abierta esta pantalla.',
          );
        }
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
    ).then((_) {
      if (!mounted) return;
      _loadRole();
      _loadChildren();
    });
  }

  Future<void> _openSettings() async {
    await openHomeSection(
      context,
      HomeSection.settings,
      current: HomeSection.home,
    );
    if (mounted) await _loadRole();
  }

  Future<void> _openTeacherProfile() async {
    await openHomeSection(
      context,
      HomeSection.teacher,
      current: HomeSection.home,
    );
    if (mounted) {
      await _loadRole();
      await _loadChildren();
    }
  }

  void _onHomeSection(HomeSection section) {
    switch (section) {
      case HomeSection.home:
        return;
      case HomeSection.profiles:
        _openProfiles();
      case HomeSection.teacher:
        _openTeacherProfile();
      case HomeSection.settings:
        _openSettings();
    }
  }

  /// Validación estricta antes de cualquier actividad: debe haber niños
  /// creados Y uno seleccionado. Si no, diálogo que lleva a perfiles.
  Future<ChildProfile?> _childForActivity() async {
    if (_loadingChildren || _childrenError) {
      AppSnackbar.warning(
        context,
        _childrenError
            ? 'No se pudieron cargar los perfiles. Abre Perfiles para reintentar.'
            : 'Espera mientras se cargan los perfiles.',
      );
      return null;
    }
    if (_children.isEmpty) {
      showAppDialog(
        context: context,
        dismissible: false, // No permitir cerrar tocando fuera.
        builder: (dialogContext) => AppDialog(
          icon: Icons.warning_amber_rounded,
          iconColor: AppColors.warning,
          title: 'Crea un perfil para comenzar',
          message: 'Así podrás guardar y consultar los resultados del niño.',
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
      return null;
    }
    if (_selectedChild == null) await _selectChild();
    return mounted ? _selectedChild : null;
  }

  Future<void> _startScreening({bool resumeSaved = false}) async {
    if (_openingScreening) return;
    _openingScreening = true;
    try {
      final child = await _childForActivity();
      if (child == null || !mounted) return;
      if (!child.consent) {
        AppSnackbar.warning(
          context,
          'Abre Perfiles y confirma la autorización del niño antes de iniciar la prueba.',
        );
        return;
      }
      if (!ChildProfile.isTargetAge(child.age)) {
        final review = await showAppConfirmDialog(
          context,
          title:
              'Prueba para niños de ${AppConstants.minChildAge} a '
              '${AppConstants.maxChildAge} años',
          message:
              'El perfil de ${child.name} indica ${child.age} años. '
              'Si no es correcto, corrige la edad en Perfiles.',
          confirmLabel: 'Ir a Perfiles',
        );
        if (review && mounted) _openProfiles();
        return;
      }
      if (!_isConnected) {
        AppSnackbar.error(
          context,
          _isCheckingConnection
              ? 'El servidor se está iniciando; puede tardar hasta un minuto. Inténtalo en unos segundos.'
              : 'Toca el indicador de conexión y elige «Comprobar de nuevo».',
        );
        return;
      }
      if (resumeSaved) {
        await context.pushScreen(
          ScreeningTestScreen(
            userId: widget.userId!,
            childId: child.id,
            resumeSaved: true,
          ),
        );
        return;
      }
      final confirmed = await showAppConfirmDialog(
        context,
        title: 'Comenzar la prueba',
        message: 'Las respuestas se guardarán en el perfil de ${child.name}.',
        confirmLabel: 'Comenzar',
      );
      if (!confirmed || !mounted) return;
      await context.pushScreen(
        ScreeningTestLoadingScreen(userId: widget.userId!, childId: child.id),
      );
    } finally {
      _openingScreening = false;
    }
  }

  Future<void> _openGames() async {
    final child = await _childForActivity();
    if (child == null || !mounted) return;
    await context.pushScreen(
      GamesMenuScreen(userId: widget.userId!, childId: child.id),
    );
    if (mounted) await _loadRecentActivities();
  }

  Future<void> _resumePractice(PracticeGame game) async {
    final child = _selectedChild;
    if (_openingPractice || child == null || widget.userId == null) return;
    _openingPractice = true;
    try {
      await game.play(context, widget.userId!, child.id);
      if (mounted) await _loadRecentActivities();
    } catch (_) {
      if (mounted) AppSnackbar.error(context, 'No se pudo abrir la actividad.');
    } finally {
      _openingPractice = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasRecent =
        _selectedChild != null && _recentChildId == _selectedChild?.id;
    final screening = hasRecent ? _recentScreening : null;
    return AppScaffold(
      background: const WaveBackground(),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xxl,
                AppSpacing.lg,
                AppSpacing.xxl,
                AppSpacing.lg,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1080),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FadeSlideIn(
                        child: HomeHeader(
                          selectedChild: _selectedChild,
                          hasChildren: _children.isNotEmpty,
                          onSelectChild: _selectChild,
                          onLogout: _loggingOut ? null : _logout,
                          isCheckingConnection: _isCheckingConnection,
                          isConnected: _isConnected,
                          onRetryConnection: _checkConnection,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      const ApkUpdateNotice(),
                      _MainMenu(
                        onScreening: _startScreening,
                        onGames: _openGames,
                      ),
                      const SizedBox(height: AppSpacing.xxl),
                      _RecentPanels(
                        hasProfile: _selectedChild != null,
                        screening: [
                          if (screening != null && screening.rounds.isNotEmpty)
                            RecentActivityEntry(
                              title: 'Prueba de cribado',
                              done: screening.rounds.length,
                              total: ScreeningTestController.totalTasks,
                              unit: 'tareas',
                              icon: Icons.assignment_turned_in_rounded,
                              color: AppColors.primary,
                              savedAt: screening.savedAt,
                              onOpen: () => _startScreening(resumeSaved: true),
                            ),
                        ],
                        practice: [
                          if (hasRecent)
                            ...RecentActivityEntry.forPractice(
                              _recentPractice,
                              _resumePractice,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(
              top: AppSpacing.xs,
              bottom: AppSpacing.md,
            ),
            child: FloatingHomeNav(
              selected: HomeSection.home,
              isTeacher: _isTeacher,
              onSelected: _onHomeSection,
            ),
          ),
        ],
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
      title: 'Prueba de cribado',
      subtitle: '32 tareas · unos 15 minutos',
      description:
          'Identifica señales que pueden requerir una consulta profesional.',
      icon: Icons.child_care_rounded,
      gradient: AppColors.menuScreeningGradient,
      actionLabel: '¡Empezar la prueba!',
      helpTopic: TeacherHelp.screening,
      onTap: onScreening,
    );

    final gamesCard = MainMenuCard(
      title: 'Juegos de práctica',
      subtitle: '5 actividades lúdicas',
      description: 'Practica letras, sonidos y palabras a tu ritmo.',
      icon: Icons.sports_esports_rounded,
      mood: MascotMood.cheer,
      gradient: AppColors.menuGamesGradient,
      actionLabel: '¡Vamos a jugar!',
      helpTopic: TeacherHelp.practice,
      onTap: onGames,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Actividades', style: theme.textTheme.titleLarge),
        const SizedBox(height: AppSpacing.md),
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 500) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  screeningCard,
                  const SizedBox(height: AppSpacing.md),
                  gamesCard,
                ],
              );
            }
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: screeningCard),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: gamesCard),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

/// Lo que quedó a medias: las pruebas y los juegos, cada uno en su panel.
class _RecentPanels extends StatelessWidget {
  final bool hasProfile;
  final List<RecentActivityEntry> screening;
  final List<RecentActivityEntry> practice;

  const _RecentPanels({
    required this.hasProfile,
    required this.screening,
    required this.practice,
  });

  @override
  Widget build(BuildContext context) {
    final tests = RecentActivities(
      title: 'Pruebas sin terminar',
      icon: Icons.assignment_rounded,
      accent: AppColors.primary,
      entries: screening,
      emptyMessage: hasProfile
          ? 'No hay ninguna prueba a medias.'
          : 'Elige un perfil para ver sus pruebas.',
    );
    final games = RecentActivities(
      entries: practice,
      emptyMessage: hasProfile
          ? 'No hay ningún juego a medias.'
          : 'Elige un perfil para ver sus juegos.',
    );
    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth < 640
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.lg,
              children: [tests, games],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.md,
              children: [
                Expanded(child: tests),
                Expanded(child: games),
              ],
            ),
    );
  }
}
