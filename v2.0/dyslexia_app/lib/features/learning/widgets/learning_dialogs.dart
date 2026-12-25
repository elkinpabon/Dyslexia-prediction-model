import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../models/learning_dashboard.dart';
import 'student_progress_card.dart';

/// Fila tocable de los diálogos de selección.
class _ChoiceTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback? onTap;

  const _ChoiceTile({
    required this.icon,
    required this.color,
    required this.title,
    this.subtitle,
    this.selected = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final enabled = onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      selected: selected,
      child: Opacity(
        opacity: enabled ? 1 : 0.55,
        child: Material(
          color: selected
              ? AppColors.primary.withValues(alpha: 0.10)
              : colors.surfaceAlt,
          borderRadius: AppRadius.mdAll,
          child: InkWell(
            borderRadius: AppRadius.mdAll,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.16),
                        borderRadius: AppRadius.smAll,
                      ),
                      child: Icon(icon, color: color, size: 21),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            title,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (subtitle != null)
                            Text(
                              subtitle!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Icon(
                      selected
                          ? Icons.check_circle_rounded
                          : Icons.chevron_right_rounded,
                      color: selected
                          ? AppColors.primary
                          : colors.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Widget _cancelAction(BuildContext context, [String label = 'Cancelar']) =>
    OverflowBar(
      alignment: MainAxisAlignment.center,
      children: [
        AppButton.outline(
          label: label,
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );

/// Elige la actividad que se asignará a [student]. Devuelve su identificador.
Future<String?> showAssignActivityDialog(
  BuildContext context, {
  required LearningStudent student,
  required List<LearningOption> activities,
}) => showAppDialog<String>(
  context: context,
  builder: (dialog) {
    final age = student.age;
    final outOfRange =
        age != null &&
        (age < AppConstants.minChildAge || age > AppConstants.maxChildAge);
    return DialogFrame(
      maxWidth: 520,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const DialogHeading(
            icon: Icons.add_task_rounded,
            color: AppColors.primary,
            title: 'Asignar actividad',
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Elige qué hará ${student.name}. Después genera el código para '
            'que la abra.',
            textAlign: TextAlign.center,
            style: Theme.of(dialog).textTheme.bodyMedium?.copyWith(
              color: dialog.colors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          for (final activity in activities) ...[
            Builder(
              builder: (_) {
                final (icon, color) = learningActivityVisual(activity.id);
                final screening = activity.id == 'screening_test';
                final blocked = screening && outOfRange;
                final rounds = activity.rounds;
                return _ChoiceTile(
                  icon: icon,
                  color: color,
                  title: activity.name,
                  subtitle: blocked
                      ? 'Solo para niños de ${AppConstants.minChildAge} a '
                            '${AppConstants.maxChildAge} años'
                      : screening
                      ? '${rounds ?? 32} tareas · orientativa, no diagnóstica'
                      : rounds == null
                      ? 'Práctica lúdica'
                      : 'Práctica lúdica · $rounds rondas',
                  onTap: blocked
                      ? null
                      : () => Navigator.pop(dialog, activity.id),
                );
              },
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ],
      ),
      actions: _cancelAction(dialog),
    );
  },
);

/// Elige el aula de [student]. Devuelve `''` para «sin aula».
Future<String?> showClassroomDialog(
  BuildContext context, {
  required LearningStudent student,
  required List<LearningOption> classrooms,
}) => showAppDialog<String>(
  context: context,
  builder: (dialog) => DialogFrame(
    maxWidth: 480,
    body: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DialogHeading(
          icon: Icons.meeting_room_outlined,
          color: AppColors.secondary,
          title: 'Aula de ${student.name}',
        ),
        const SizedBox(height: AppSpacing.lg),
        for (final room in [
          const LearningOption('', 'Mis niños · sin aula'),
          ...classrooms,
        ]) ...[
          _ChoiceTile(
            icon: room.id.isEmpty
                ? Icons.family_restroom_rounded
                : Icons.school_rounded,
            color: AppColors.secondary,
            title: room.name,
            selected: room.id == (student.classroomId ?? ''),
            onTap: () => Navigator.pop(dialog, room.id),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
      ],
    ),
    actions: _cancelAction(dialog),
  ),
);

/// Actividades ya entregadas por [student], con su resultado si existe.
Future<void> showStudentHistoryDialog(
  BuildContext context, {
  required LearningStudent student,
  required List<LearningHistoryEntry> entries,
}) => showAppDialog<void>(
  context: context,
  builder: (dialog) {
    final theme = Theme.of(dialog);
    final colors = dialog.colors;
    return DialogFrame(
      maxWidth: 560,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DialogHeading(
            icon: Icons.history_rounded,
            color: AppColors.primary,
            title: 'Historial de ${student.name}',
          ),
          const SizedBox(height: AppSpacing.lg),
          if (entries.isEmpty)
            Text(
              'Todavía no hay actividades entregadas.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.textSecondary,
              ),
            ),
          for (final entry in entries) ...[
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: colors.surfaceAlt,
                borderRadius: AppRadius.mdAll,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        learningActivityVisual(entry.assignment.activity).$1,
                        size: 20,
                        color: learningActivityVisual(
                          entry.assignment.activity,
                        ).$2,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          entry.assignment.activityName,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      AssignmentStatusPill(assignment: entry.assignment),
                    ],
                  ),
                  if (entry.assignment.updatedAt != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Entregada: ${formatLastUpdate(dialog, entry.assignment.updatedAt!)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                  if (entry.risk != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Riesgo orientativo: ${entry.risk}.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  if (entry.recommendation != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      entry.recommendation!,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ],
      ),
      actions: _cancelAction(dialog, 'Cerrar'),
    );
  },
);
