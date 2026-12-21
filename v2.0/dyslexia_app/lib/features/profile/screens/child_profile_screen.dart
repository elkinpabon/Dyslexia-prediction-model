import 'package:flutter/material.dart';
import 'package:logger/logger.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/child_profile.dart';
import '../../../data/models/user_profile.dart';
import '../../../data/services/db/database_service.dart';
import '../../../data/services/db/practice_progress_service.dart';
import '../../../data/services/db/screening_progress_service.dart';
import '../../../data/services/db/storage_service.dart';
import '../../../data/services/auth/account_repository.dart';
import '../../../data/services/api_exception.dart';
import '../../../shared/widgets/widgets.dart';
import '../../statistics/screens/child_statistics_screen.dart';
import '../widgets/child_card.dart';
import '../widgets/child_form_sheet.dart';
import '../widgets/profile_header.dart';

/// Pantalla de gestión de perfiles de niños.
///
/// Igual que la versión original: el padre/tutor se obtiene del
/// [StorageService] (usuario logueado) y los niños del [DatabaseService].
class ChildProfileScreen extends StatefulWidget {
  final String? classroomId;
  const ChildProfileScreen({super.key, this.classroomId});

  @override
  State<ChildProfileScreen> createState() => _ChildProfileScreenState();
}

class _ChildProfileScreenState extends State<ChildProfileScreen> {
  final _logger = Logger();
  final _databaseService = DatabaseService();
  final _storageService = StorageService();

  UserProfile? _parentProfile;
  List<ChildProfile> _children = [];
  ChildProfile? _selectedChild;
  bool _isLoading = true;
  bool _loadError = false;
  bool _deleting = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData({bool synchronize = true}) async {
    try {
      setState(() {
        _isLoading = true;
        _loadError = false;
      });

      // Obtener perfil del padre actualmente logueado.
      final parentProfile = _storageService.getUserProfile();

      if (parentProfile == null) {
        _logger.w('No hay perfil de padre cargado');
        return;
      }

      setState(() => _parentProfile = parentProfile);
      if (synchronize) {
        try {
          await AccountRepository().synchronize();
        } on ApiException catch (error) {
          if (mounted) AppSnackbar.warning(context, error.message);
        }
      }

      // Obtener niños del padre.
      final children = await _databaseService.getChildrenByTutor(
        parentProfile.id,
      );

      // Restaurar el niño seleccionado desde storage si sigue existiendo.
      final selectedId = _storageService.getSelectedChildId();
      ChildProfile? selected;
      if (selectedId != null) {
        for (final child in children) {
          if (child.id == selectedId) {
            selected = child;
            break;
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _children = children;
        _selectedChild = selected;
      });

      _logger.i('Niños cargados: ${children.length}');
    } catch (e) {
      _logger.e('Error cargando datos: $e');
      if (mounted) setState(() => _loadError = true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _selectChild(ChildProfile child) async {
    setState(() => _selectedChild = child);
    try {
      await _storageService.setSelectedChildId(child.id);
    } catch (_) {
      if (mounted) {
        AppSnackbar.error(context, 'No se pudo guardar la selección.');
      }
    }
  }

  Future<void> _saveChild(ChildFormData data, ChildProfile? child) async {
    final account = _parentProfile;
    if (account == null) {
      throw const ApiException('Inicia sesión para poder guardar perfiles.');
    }
    final repository = AccountRepository();
    if (child == null) {
      final created = await repository.createChild(
        tutorId: account.id,
        classroomId: widget.classroomId,
        name: data.name,
        age: data.age,
        gender: data.gender,
        nativeLang: data.nativeLang,
        otherLang: data.otherLang,
        consent: data.consent,
        dateOfBirth: data.dateOfBirth,
        notes: data.notes,
      );

      if (created == null) {
        throw const ApiException(
          'No se pudo cargar el perfil creado. Reintenta.',
        );
      }
      if (mounted) await _selectChild(created);
    } else {
      final success = await repository.updateChild(
        childId: child.id,
        name: data.name,
        age: data.age,
        gender: data.gender,
        nativeLang: data.nativeLang,
        otherLang: data.otherLang,
        consent: data.consent,
        dateOfBirth: data.dateOfBirth,
        notes: data.notes,
      );

      if (!success) {
        throw const ApiException('No se pudo actualizar el perfil.');
      }
    }
  }

  Future<void> _showChildForm([ChildProfile? child]) async {
    final saved = await ChildFormSheet.show(
      context,
      child: child,
      onSave: (data) => _saveChild(data, child),
    );
    if (saved == null || !mounted) return;
    await _loadData(synchronize: false);
    if (mounted) {
      AppSnackbar.success(
        context,
        child == null ? 'Perfil creado' : 'Perfil actualizado',
      );
    }
  }

  Future<void> _deleteChild(ChildProfile child) async {
    if (_deleting) return;
    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Eliminar perfil',
      message:
          '¿Estás seguro de que deseas eliminar el perfil de ${child.name}? '
          'Esta acción no se puede deshacer.',
      confirmLabel: 'Eliminar',
      icon: Icons.delete_forever_rounded,
      destructive: true,
    );
    if (!confirmed || !mounted || _deleting) return;

    _deleting = true;
    try {
      final success = await AccountRepository().deleteChild(child.id);
      if (!mounted) return;
      if (!success) throw const ApiException('No se pudo eliminar el perfil.');
      await ScreeningProgressService().clearFor(
        userId: child.tutorId,
        childId: child.id,
      );
      await const PracticeProgressService().clearFor(
        child.tutorId,
        childId: child.id,
      );
      if (!mounted) return;
      if (_selectedChild?.id == child.id) {
        await _storageService.clearSelectedChild();
      }
      if (mounted) await _loadData(synchronize: false);
      if (mounted) AppSnackbar.success(context, 'Perfil eliminado');
    } catch (error) {
      if (mounted) {
        AppSnackbar.error(
          context,
          error is ApiException
              ? error.message
              : 'No se pudo eliminar el perfil.',
        );
      }
    } finally {
      _deleting = false;
    }
  }

  void _showChildResults(ChildProfile child) {
    // Mismos argumentos que la versión original de la pantalla.
    context.pushScreen(ChildStatisticsScreen(child: child, childId: child.id));
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ScreenHeader(
            title: 'Perfiles de niños',
            subtitle: 'Gestiona los perfiles y revisa sus resultados',
            trailing: _isLoading || _children.isEmpty
                ? null
                : AppButton(
                    label: 'Nuevo perfil',
                    icon: Icons.add_rounded,
                    onPressed: _showChildForm,
                  ),
          ),
          Expanded(child: _buildContent()),
        ],
      ),
    );
  }

  Widget _buildContent() {
    if (_isLoading) {
      return const SkeletonList(itemCount: 3);
    }
    if (_loadError) {
      return ErrorState(
        title: 'No se pudieron cargar los perfiles',
        message: 'Inténtalo de nuevo.',
        onRetry: _loadData,
      );
    }
    if (_children.isEmpty) {
      return EmptyState(
        icon: Icons.child_care_rounded,
        title: 'No hay perfiles de niños',
        message: 'Crea un perfil para el niño que va a usar la aplicación.',
        actionLabel: 'Crear perfil',
        onAction: _showChildForm,
      );
    }
    return _ChildrenList(
      parentProfile: _parentProfile,
      children: _children,
      selectedChildId: _selectedChild?.id,
      onSelect: _selectChild,
      onViewResults: _showChildResults,
      onEdit: _showChildForm,
      onDelete: _deleteChild,
    );
  }
}

/// Lista de niños con cabecera del tutor e instrucciones.
class _ChildrenList extends StatelessWidget {
  final UserProfile? parentProfile;
  final List<ChildProfile> children;
  final String? selectedChildId;
  final ValueChanged<ChildProfile> onSelect;
  final ValueChanged<ChildProfile> onViewResults;
  final ValueChanged<ChildProfile> onEdit;
  final ValueChanged<ChildProfile> onDelete;

  const _ChildrenList({
    required this.parentProfile,
    required this.children,
    required this.selectedChildId,
    required this.onSelect,
    required this.onViewResults,
    required this.onEdit,
    required this.onDelete,
  });

  // Cabecera (tutor + instrucciones) ocupa los dos primeros índices.
  static const int _headerItems = 2;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListView.builder(
      padding: AppSpacing.screen,
      itemCount: children.length + _headerItems,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
            child: FadeSlideIn(child: TutorInfoCard(profile: parentProfile)),
          );
        }
        if (index == 1) {
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.lg),
            child: Text(
              'Selecciona un perfil de niño para ver sus resultados',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          );
        }

        final child = children[index - _headerItems];
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.lg),
          child: FadeSlideIn.staggered(
            index: index - _headerItems,
            child: ChildCard(
              child: child,
              isSelected: selectedChildId == child.id,
              onSelect: () => onSelect(child),
              onViewResults: () => onViewResults(child),
              onEdit: () => onEdit(child),
              onDelete: () => onDelete(child),
            ),
          ),
        );
      },
    );
  }
}
