import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/services/api_exception.dart';
import '../../../data/services/auth/mobile_auth_service.dart';
import '../../../shared/widgets/widgets.dart';
import '../../profile/screens/child_profile_screen.dart';
import '../models/learning_dashboard.dart';
import '../services/learning_repository.dart';

class LearningDashboardScreen extends StatefulWidget {
  const LearningDashboardScreen({super.key});

  @override
  State<LearningDashboardScreen> createState() =>
      _LearningDashboardScreenState();
}

class _LearningDashboardScreenState extends State<LearningDashboardScreen> {
  final _repository = LearningRepository();
  LearningDashboard? _dashboard;
  String _classroom = '';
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
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Nueva aula'),
        scrollable: true,
        content: TextField(
          autofocus: true,
          maxLength: 100,
          decoration: const InputDecoration(labelText: 'Nombre del aula'),
          onChanged: (value) => name = value.trim(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Crear'),
          ),
        ],
      ),
    );
    if (saved == true && mounted) {
      await _change(() => _repository.createClassroom(name));
    }
  }

  Future<void> _choose(
    String title,
    List<LearningOption> options,
    Future<void> Function(String) onChoose,
  ) async {
    final value = await showDialog<String>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: Text(title),
        children: [
          for (final option in options)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialog, option.id),
              child: Text(option.name),
            ),
        ],
      ),
    );
    if (value != null && mounted) await _change(() => onChoose(value));
  }

  Future<void> _showCode(LearningAssignment activity) => _change(() async {
    final code = await _repository.code(activity.id);
    if (!mounted) return;
    final sameDevice = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: const Text('Código de estudiante'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SelectableText(
              code,
              style: Theme.of(dialog).textTheme.displayMedium,
            ),
            const Text(
              'En el otro equipo: Soy estudiante → escribe este código. Caduca en 10 minutos.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Clipboard.setData(ClipboardData(text: code)),
            child: const Text('Copiar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cerrar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Usar aquí'),
          ),
        ],
      ),
    );
    if (sameDevice != true || !mounted) return;
    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Entregar el dispositivo',
      message:
          'Se cerrará la sesión adulta. Para ver los perfiles, vuelve a iniciar sesión.',
      confirmLabel: 'Continuar',
    );
    if (!confirmed || !mounted) return;
    await MobileAuthService().logout();
    if (mounted) {
      Navigator.of(context).pushNamedAndRemoveUntil(
        AppRoutes.student,
        (_) => false,
        arguments: code,
      );
    }
  });

  Future<void> _cancel(LearningAssignment assignment) async {
    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Cancelar actividad',
      message:
          'Se perderá el avance de esta actividad y el código dejará de funcionar.',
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
    await showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('Historial de ${student.name}'),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (entries.isEmpty)
              const Text('Todavía no hay actividades entregadas.'),
            for (final entry in entries) ...[
              Text(
                entry.assignment.activityName,
                style: Theme.of(dialog).textTheme.titleSmall,
              ),
              Text(entry.assignment.statusLabel),
              if (entry.risk != null)
                Text('Riesgo orientativo: ${entry.risk}.'),
              if (entry.recommendation != null) Text(entry.recommendation!),
              const Divider(),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  });

  @override
  Widget build(BuildContext context) {
    final dashboard = _dashboard;
    final students = dashboard?.students.where(
      (student) => _classroom.isEmpty
          ? student.classroomId == null
          : student.classroomId == _classroom,
    );
    return AppScaffold(
      body: Column(
        children: [
          ScreenHeader(
            title: 'Seguimiento de estudiantes',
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
                : ListView(
                    padding: AppSpacing.screen,
                    children: [
                      Wrap(
                        spacing: AppSpacing.md,
                        runSpacing: AppSpacing.sm,
                        children: [
                          AppButton.outline(
                            label: _classroom.isEmpty
                                ? 'Gestionar perfiles'
                                : 'Crear perfil en aula',
                            onPressed: _openProfiles,
                          ),
                          if (dashboard.isTeacher)
                            AppButton.outline(
                              label: 'Nueva aula',
                              onPressed: _saving ? null : _createClassroom,
                            )
                          else
                            AppButton.outline(
                              label: 'Activar modo docente',
                              onPressed: _saving
                                  ? null
                                  : () => _change(() async {
                                      await _repository.enableTeacher();
                                      await MobileAuthService()
                                          .cacheTeacherRole(true);
                                    }),
                            ),
                        ],
                      ),
                      if (dashboard.classrooms.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.md),
                        DropdownButton<String>(
                          value: _classroom,
                          isExpanded: true,
                          items: [
                            const DropdownMenuItem(
                              value: '',
                              child: Text('Mis niños · sin aula'),
                            ),
                            for (final room in dashboard.classrooms)
                              DropdownMenuItem(
                                value: room.id,
                                child: Text(room.name),
                              ),
                          ],
                          onChanged: (value) =>
                              setState(() => _classroom = value ?? ''),
                        ),
                      ],
                      if (_error != null)
                        StatusBanner(
                          type: StatusBannerType.warning,
                          message: _error!,
                        ),
                      if (students == null || students.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(
                            vertical: AppSpacing.xl,
                          ),
                          child: Text(
                            'Todavía no hay perfiles aquí. Puedes crear uno desde Gestionar perfiles.',
                          ),
                        ),
                      for (final student
                          in students ?? const <LearningStudent>[])
                        _studentCard(student, dashboard),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _studentCard(LearningStudent student, LearningDashboard dashboard) {
    final assignment = student.assignment;
    final active = assignment?.canOpen == true;
    final time = assignment?.updatedAt;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(student.name, style: Theme.of(context).textTheme.titleLarge),
            Text(
              assignment == null
                  ? 'Sin actividad asignada'
                  : '${assignment.activityName} · ${assignment.statusLabel}',
            ),
            if (assignment != null) ...[
              const SizedBox(height: AppSpacing.sm),
              LinearProgressIndicator(
                value: assignment.completedRounds / assignment.expectedRounds,
              ),
              Text(
                '${assignment.completedRounds} de ${assignment.expectedRounds} rondas'
                '${time == null ? '' : ' · ${MaterialLocalizations.of(context).formatShortDate(time)} '
                          '${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(time))}'}',
              ),
            ],
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                if (!active)
                  TextButton(
                    onPressed: _saving
                        ? null
                        : () => _choose(
                            'Asignar actividad',
                            dashboard.activities,
                            (activity) =>
                                _repository.assign(student.id, activity),
                          ),
                    child: const Text('Asignar actividad'),
                  ),
                if (active) ...[
                  TextButton(
                    onPressed: _saving ? null : () => _showCode(assignment!),
                    child: const Text('Generar código'),
                  ),
                  TextButton(
                    onPressed: _saving ? null : () => _cancel(assignment!),
                    child: const Text('Cancelar actividad'),
                  ),
                ],
                if (assignment?.status == 'pending_result')
                  TextButton(
                    onPressed: _saving
                        ? null
                        : () => _change(
                            () => _repository.evaluate(assignment!.id),
                          ),
                    child: const Text('Consultar resultado'),
                  ),
                TextButton(
                  onPressed: _saving ? null : () => _showHistory(student),
                  child: const Text('Historial'),
                ),
                if (dashboard.classrooms.isNotEmpty)
                  TextButton(
                    onPressed: _saving
                        ? null
                        : () => _choose(
                            'Ubicación del perfil',
                            [
                              const LearningOption('', 'Mis niños · sin aula'),
                              ...dashboard.classrooms,
                            ],
                            (room) => _repository.enroll(
                              student.id,
                              room.isEmpty ? null : room,
                            ),
                          ),
                    child: const Text('Cambiar aula'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
