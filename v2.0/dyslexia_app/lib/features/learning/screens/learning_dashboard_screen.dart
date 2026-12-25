import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/services/api_exception.dart';
import '../../../data/services/auth/mobile_auth_service.dart';
import '../../../shared/widgets/widgets.dart';
import '../../profile/screens/child_profile_screen.dart';
import '../models/learning_dashboard.dart';
import '../services/learning_repository.dart';
import '../widgets/learning_dialogs.dart';
import '../widgets/student_code_dialog.dart';
import '../widgets/student_progress_card.dart';

/// Grupos en los que se puede filtrar la lista de estudiantes.
enum _Filter {
  all('Todos'),
  resume('Por retomar'),
  assigned('Por iniciar'),
  pending('Resultado pendiente'),
  idle('Sin actividad');

  final String label;
  const _Filter(this.label);

  bool matches(LearningStudent student) {
    final assignment = student.assignment;
    return switch (this) {
      all => true,
      resume => assignment?.canResume == true,
      assigned => assignment?.status == 'assigned',
      pending => assignment?.status == 'pending_result',
      idle => assignment == null || assignment.status == 'completed',
    };
  }
}

class LearningDashboardScreen extends StatefulWidget {
  final LearningRepository? repository;

  const LearningDashboardScreen({super.key, this.repository});

  @override
  State<LearningDashboardScreen> createState() =>
      _LearningDashboardScreenState();
}

class _LearningDashboardScreenState extends State<LearningDashboardScreen> {
  late final _repository = widget.repository ?? LearningRepository();
  LearningDashboard? _dashboard;
  String _classroom = '';
  _Filter _filter = _Filter.all;
  String? _error;
  Timer? _refresh;
  bool _loading = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    _refresh = Timer.periodic(const Duration(seconds: 15), (_) {
      if (ModalRoute.of(context)?.isCurrent == true) unawaited(_load());
    });
  }

  @override
  void dispose() {
    _refresh?.cancel();
    super.dispose();
  }

  String _message(Object error) => error is ApiException
      ? error.message
      : 'No se pudo completar la operación. Intenta de nuevo.';

  Future<void> _load() async {
    if (_loading) return;
    _loading = true;
    try {
      final dashboard = await _repository.dashboard();
      if (mounted) {
        setState(() {
          _dashboard = dashboard;
          _error = null;
          // El aula elegida pudo archivarse desde otro dispositivo.
          if (!dashboard.classrooms.any((room) => room.id == _classroom)) {
            _classroom = '';
          }
        });
      }
      unawaited(MobileAuthService().cacheTeacherRole(dashboard.isTeacher));
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    } finally {
      _loading = false;
    }
  }

  Future<void> _change(Future<void> Function() work) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await work();
      if (mounted) await _load();
    } catch (error) {
      if (mounted) AppSnackbar.error(context, _message(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _createClassroom() async {
    var name = '';
    final saved = await showAppDialog<bool>(
      context: context,
      builder: (dialog) => AppDialog(
        icon: Icons.school_rounded,
        iconColor: AppColors.secondary,
        title: 'Nueva aula',
        message: 'Agrupa a tus estudiantes para seguir su avance.',
        content: TextField(
          autofocus: true,
          maxLength: 100,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Nombre del aula'),
          onChanged: (value) => name = value.trim(),
          onSubmitted: (_) => Navigator.pop(dialog, true),
        ),
        actions: [
          AppButton.outline(
            label: 'Cancelar',
            onPressed: () => Navigator.pop(dialog),
          ),
          AppButton(
            label: 'Crear aula',
            onPressed: () => Navigator.pop(dialog, true),
          ),
        ],
      ),
    );
    if (saved != true || !mounted) return;
    if (name.isEmpty) {
      AppSnackbar.warning(context, 'Escribe el nombre del aula.');
      return;
    }
    await _change(() => _repository.createClassroom(name));
  }

  Future<void> _assign(LearningStudent student) async {
    final activity = await showAssignActivityDialog(
      context,
      student: student,
      activities: _dashboard?.activities ?? const [],
    );
    if (activity == null || !mounted) return;
    await _change(() => _repository.assign(student.id, activity));
  }

  Future<void> _move(LearningStudent student) async {
    final room = await showClassroomDialog(
      context,
      student: student,
      classrooms: _dashboard?.classrooms ?? const [],
    );
    if (room == null || room == (student.classroomId ?? '') || !mounted) {
      return;
    }
    await _change(
      () => _repository.enroll(student.id, room.isEmpty ? null : room),
    );
  }

  /// Genera el código con el que el estudiante inicia o retoma la actividad
  /// y, si el adulto lo pide, le entrega este mismo dispositivo.
  Future<void> _openActivity(LearningStudent student) async {
    final assignment = student.assignment;
    if (assignment == null || _saving) return;
    if (assignment.isLive) {
      final proceed = await showAppConfirmDialog(
        context,
        title: '¿Sigue en la actividad?',
        message:
            '${student.name} envió avance hace menos de dos minutos. Si '
            'todavía está en otro dispositivo, un código nuevo cerrará esa '
            'sesión. Lo que ya envió se conserva.',
        confirmLabel: 'Generar código',
        cancelLabel: 'Esperar',
        icon: Icons.wifi_tethering_rounded,
        iconColor: AppColors.warning,
      );
      if (!proceed || !mounted) return;
    }
    await _change(() async {
      final code = await _repository.code(assignment.id);
      if (!mounted) return;
      final sameDevice = await showStudentCodeDialog(
        context,
        student: student,
        assignment: assignment,
        code: code,
      );
      if (sameDevice != true || !mounted) return;
      final confirmed = await showAppConfirmDialog(
        context,
        title: 'Entregar el dispositivo',
        message:
            'Se cerrará tu sesión para que ${student.name} solo vea su '
            'actividad. Al terminar, vuelve a iniciar sesión.',
        confirmLabel: 'Entregar',
        icon: Icons.tablet_android_rounded,
      );
      if (!confirmed || !mounted) return;
      await MobileAuthService().logout();
      if (mounted) {
        Navigator.of(context).pushNamedAndRemoveUntil(
          AppRoutes.student,
          (_) => false,
          arguments: code.code,
        );
      }
    });
  }

  Future<void> _cancel(LearningStudent student) async {
    final assignment = student.assignment;
    if (assignment == null) return;
    final unit = assignment.unit;
    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Cancelar actividad',
      message: assignment.completedRounds > 0
          ? '${student.name} perderá las ${assignment.completedRounds} $unit '
                'que ya hizo y el código dejará de funcionar.'
          : 'La actividad de ${student.name} se quitará y el código dejará '
                'de funcionar.',
      confirmLabel: 'Cancelar actividad',
      cancelLabel: 'Conservar',
      destructive: true,
    );
    if (confirmed && mounted) {
      await _change(() => _repository.cancel(assignment.id));
    }
  }

  Future<void> _openProfiles() async {
    await context.pushScreen(
      ChildProfileScreen(classroomId: _classroom.isEmpty ? null : _classroom),
    );
    if (mounted) await _load();
  }

  Future<void> _showHistory(LearningStudent student) => _change(() async {
    final entries = await _repository.history(student.id);
    if (!mounted) return;
    await showStudentHistoryDialog(context, student: student, entries: entries);
  });

  @override
  Widget build(BuildContext context) {
    final dashboard = _dashboard;
    return AppScaffold(
      body: Column(
        children: [
          ScreenHeader(
            title: 'Seguimiento de estudiantes',
            subtitle: 'Asigna, inicia y retoma actividades',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const ThemeToggleButton(),
                const SizedBox(width: AppSpacing.sm),
                IconButton(
                  tooltip: 'Actualizar progreso',
                  onPressed: _load,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
          ),
          Expanded(
            child: dashboard == null
                ? (_error == null
                      ? const Center(child: CircularProgressIndicator())
                      : ErrorState(message: _error, onRetry: _load))
                : _content(context, dashboard),
          ),
        ],
      ),
    );
  }

  Widget _content(BuildContext context, LearningDashboard dashboard) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final inRoom = dashboard.students
        .where(
          (student) => _classroom.isEmpty
              ? student.classroomId == null
              : student.classroomId == _classroom,
        )
        .toList();
    final counts = {
      for (final filter in _Filter.values)
        filter: inRoom.where(filter.matches).length,
    };
    final visible = inRoom.where(_filter.matches).toList();

    final compact = context.isCompactLandscape;
    final tools = <Widget>[
      if (dashboard.classrooms.isNotEmpty)
        _ClassroomSelector(
          value: _classroom,
          classrooms: dashboard.classrooms,
          onChanged: (value) => setState(() {
            _classroom = value;
            _filter = _Filter.all;
          }),
        ),
      AppButton.outline(
        label: _classroom.isEmpty
            ? 'Gestionar perfiles'
            : 'Crear perfil en aula',
        icon: Icons.people_alt_outlined,
        onPressed: _openProfiles,
      ),
      if (dashboard.isTeacher)
        AppButton.outline(
          label: 'Nueva aula',
          icon: Icons.add_rounded,
          onPressed: _saving ? null : _createClassroom,
        )
      else
        AppButton.outline(
          label: 'Activar modo docente',
          icon: Icons.school_outlined,
          onPressed: _saving
              ? null
              : () => _change(() async {
                  await _repository.enableTeacher();
                  await MobileAuthService().cacheTeacherRole(true);
                }),
        ),
    ];
    final chips = <Widget>[
      if (inRoom.isNotEmpty)
        for (final filter in _Filter.values)
          if (filter == _Filter.all || filter == _filter || counts[filter]! > 0)
            ChoiceChip(
              label: Text('${filter.label} · ${counts[filter]}'),
              selected: filter == _filter,
              onSelected: (_) => setState(() => _filter = filter),
            ),
    ];
    Widget strip(List<Widget> items) => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (index, item) in items.indexed)
            Padding(
              padding: EdgeInsets.only(left: index == 0 ? 0 : AppSpacing.sm),
              child: item,
            ),
        ],
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        // En tablet la lista no se estira a todo el ancho.
        final side = math.max(AppSpacing.xxl, (constraints.maxWidth - 920) / 2);
        return ListView(
          padding: EdgeInsets.fromLTRB(side, 0, side, AppSpacing.xxl),
          children: [
            // En un celular horizontal el alto es escaso: filtros y botones
            // comparten una sola fila deslizable para dejar ver la lista.
            if (compact)
              strip([...chips, ...tools])
            else ...[
              Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.sm,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: tools,
              ),
              if (chips.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                strip(chips),
              ],
            ],
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.md),
              StatusBanner(type: StatusBannerType.warning, message: _error!),
            ],
            if (inRoom.isEmpty)
              EmptyState(
                icon: Icons.groups_rounded,
                title: 'Todavía no hay perfiles aquí',
                message: 'Crea un perfil para asignarle una actividad.',
                actionLabel: _classroom.isEmpty
                    ? 'Gestionar perfiles'
                    : 'Crear perfil en aula',
                onAction: _openProfiles,
              )
            else ...[
              if (visible.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
                  child: Column(
                    children: [
                      Text(
                        'Ningún estudiante está en «${_filter.label}».',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(() => _filter = _Filter.all),
                        child: const Text('Ver todos'),
                      ),
                    ],
                  ),
                ),
              for (final student in visible)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.md),
                  child: StudentProgressCard(
                    key: ValueKey(student.id),
                    student: student,
                    busy: _saving,
                    canMove: dashboard.classrooms.isNotEmpty,
                    onAssign: () => _assign(student),
                    onOpen: () => _openActivity(student),
                    onCancel: () => _cancel(student),
                    onEvaluate: () => _change(
                      () => _repository.evaluate(student.assignment!.id),
                    ),
                    onHistory: () => _showHistory(student),
                    onMove: () => _move(student),
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}

/// Selector de aula con el mismo alto que los botones de la barra.
class _ClassroomSelector extends StatelessWidget {
  final String value;
  final List<LearningOption> classrooms;
  final ValueChanged<String> onChanged;

  const _ClassroomSelector({
    required this.value,
    required this.classrooms,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      width: 300,
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Icon(Icons.meeting_room_outlined, color: colors.textSecondary),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: value,
                isExpanded: true,
                borderRadius: AppRadius.mdAll,
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: Text(
                      'Mis niños · sin aula',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  for (final room in classrooms)
                    DropdownMenuItem(
                      value: room.id,
                      child: Text(room.name, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (value) => onChanged(value ?? ''),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
