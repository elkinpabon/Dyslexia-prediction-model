import 'package:flutter/material.dart';
import 'package:logger/logger.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/child_profile.dart';
import '../../../data/models/user_profile.dart';
import '../../../data/services/db/database_service.dart';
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
  const ChildProfileScreen({super.key});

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

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      setState(() => _isLoading = true);

      // Obtener perfil del padre actualmente logueado.
      final parentProfile = _storageService.getUserProfile();

      if (parentProfile == null) {
        _logger.w('No hay perfil de padre cargado');
        return;
      }

      setState(() => _parentProfile = parentProfile);
      try {
        await AccountRepository().synchronize();
      } on ApiException catch (error) {
        if (mounted) AppSnackbar.warning(context, error.message);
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

      setState(() {
        _children = children;
        _selectedChild = selected;
      });

      _logger.i('Niños cargados: ${children.length}');
    } catch (e) {
      _logger.e('Error cargando datos: $e');
      if (mounted) AppSnackbar.error(context, 'Error al cargar los datos');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _selectChild(ChildProfile child) async {
    setState(() => _selectedChild = child);
    await _storageService.setSelectedChildId(child.id);
  }

  Future<void> _createNewChild(ChildFormData data) async {
    try {
      if (_parentProfile == null) {
        AppSnackbar.error(context, 'No hay perfil de padre cargado');
        return;
      }

      final newChild = await AccountRepository().createChild(
        tutorId: _parentProfile!.id,
        name: data.name,
        age: data.age,
        gender: data.gender,
        nativeLang: data.nativeLang,
        otherLang: data.otherLang,
        consent: data.consent,
        dateOfBirth: data.dateOfBirth,
        notes: data.notes,
      );

      if (!mounted) return;
      if (newChild != null) {
        setState(() {
          _children.add(newChild);
          _selectedChild = newChild;
        });
        await _storageService.setSelectedChildId(newChild.id);
        if (mounted) AppSnackbar.success(context, 'Niño creado exitosamente');
      } else {
        AppSnackbar.error(context, 'Error al crear el niño');
      }
    } catch (e) {
      _logger.e('Error creando niño: $e');
      if (mounted) {
        AppSnackbar.error(
          context,
          e is ApiException ? e.message : 'Error al crear el niño',
        );
      }
    }
  }

  Future<void> _showCreateChildSheet() async {
    final data = await ChildFormSheet.show(context);
    if (data == null) return;
    await _createNewChild(data);
  }

  Future<void> _editChild(ChildProfile child) async {
    final data = await ChildFormSheet.show(context, child: child);
    if (data == null || !mounted) return;

    try {
      final success = await AccountRepository().updateChild(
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

      if (!mounted) return;
      if (success) {
        await _loadData();
        if (mounted) AppSnackbar.success(context, 'Perfil actualizado');
      } else {
        AppSnackbar.error(context, 'Error al actualizar');
      }
    } catch (e) {
      _logger.e('Error actualizando niño: $e');
      if (mounted) {
        AppSnackbar.error(
          context,
          e is ApiException ? e.message : 'Error al actualizar',
        );
      }
    }
  }

  Future<void> _deleteChild(ChildProfile child) async {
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
    if (!confirmed || !mounted) return;

    bool success;
    try {
      success = await AccountRepository().deleteChild(child.id);
    } on ApiException catch (error) {
      if (mounted) AppSnackbar.error(context, error.message);
      return;
    }
    if (!mounted) return;

    if (success) {
      if (_selectedChild?.id == child.id) {
        await _storageService.clearSelectedChild();
      }
      await _loadData();
      if (mounted) AppSnackbar.success(context, 'Perfil eliminado');
    } else {
      AppSnackbar.error(context, 'Error al eliminar');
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
                    onPressed: _showCreateChildSheet,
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
    if (_children.isEmpty) {
      return EmptyState(
        icon: Icons.child_care_rounded,
        title: 'No hay perfiles de niños',
        message: 'Crea el primer perfil de tu niño para empezar',
        actionLabel: 'Crear perfil',
        onAction: _showCreateChildSheet,
      );
    }
    return _ChildrenList(
      parentProfile: _parentProfile,
      children: _children,
      selectedChildId: _selectedChild?.id,
      onSelect: _selectChild,
      onViewResults: _showChildResults,
      onEdit: _editChild,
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
