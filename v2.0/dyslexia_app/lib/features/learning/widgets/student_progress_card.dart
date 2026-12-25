import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../../games/practice_game.dart';
import '../models/learning_dashboard.dart';

/// Icono y color con los que se reconoce cada actividad asignable.
(IconData, Color) learningActivityVisual(String? activity) {
  if (activity == 'screening_test') {
    return (Icons.fact_check_rounded, AppColors.screening);
  }
  final game = PracticeGame.values
      .where((game) => game.id == activity)
      .firstOrNull;
  return game == null
      ? (Icons.extension_rounded, AppColors.primary)
      : (game.icon, game.color);
}

/// «hoy 10:32», «ayer 18:05» o la fecha corta con la hora.
String formatLastUpdate(BuildContext context, DateTime time) {
  final texts = MaterialLocalizations.of(context);
  final hour = texts.formatTimeOfDay(
    TimeOfDay.fromDateTime(time),
    alwaysUse24HourFormat: true,
  );
  final today = DateUtils.dateOnly(DateTime.now());
  final days = today.difference(DateUtils.dateOnly(time)).inDays;
  return switch (days) {
    0 => 'hoy $hour',
    1 => 'ayer $hour',
    _ => '${texts.formatShortDate(time)} $hour',
  };
}

/// Etiqueta de color con el estado de la actividad asignada.
class AssignmentStatusPill extends StatelessWidget {
  final LearningAssignment? assignment;

  const AssignmentStatusPill({super.key, required this.assignment});

  static (Color, IconData) styleOf(String? status) => switch (status) {
    'assigned' => (AppColors.info, Icons.schedule_rounded),
    'in_progress' => (AppColors.success, Icons.play_circle_fill_rounded),
    'stale' => (AppColors.warning, Icons.pause_circle_filled_rounded),
    'pending_result' => (AppColors.primary, Icons.hourglass_top_rounded),
    'completed' => (AppColors.secondary, Icons.check_circle_rounded),
    _ => (AppColors.textSecondaryLight, Icons.remove_circle_outline_rounded),
  };

  @override
  Widget build(BuildContext context) {
    final (color, icon) = styleOf(assignment?.status);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.24 : 0.14),
        borderRadius: AppRadius.pillAll,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              assignment?.statusLabel ?? 'Sin actividad',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: context.colors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tarjeta de un estudiante en el seguimiento: qué tiene asignado, hasta
/// dónde llegó y la acción que toca ahora (iniciar, retomar o consultar).
class StudentProgressCard extends StatelessWidget {
  final LearningStudent student;
  final bool busy;
  final bool canMove;
  final VoidCallback onAssign;
  final VoidCallback onOpen;
  final VoidCallback onCancel;
  final VoidCallback onEvaluate;
  final VoidCallback onHistory;
  final VoidCallback onMove;

  const StudentProgressCard({
    super.key,
    required this.student,
    required this.busy,
    required this.canMove,
    required this.onAssign,
    required this.onOpen,
    required this.onCancel,
    required this.onEvaluate,
    required this.onHistory,
    required this.onMove,
  });

  /// Qué ocurre con la actividad, dicho para quien acompaña al estudiante.
  static String? hintFor(LearningAssignment? assignment) {
    if (assignment == null) return null;
    final unit = assignment.isScreening ? 'tarea' : 'ronda';
    final place =
        '$unit ${assignment.nextRound} de ${assignment.expectedRounds}';
    return switch (assignment.status) {
      'assigned' =>
        'Todavía no empieza. Genera un código para que abra la actividad.',
      'in_progress' => 'Avance reciente: va en la $place.',
      'stale' =>
        'Se quedó en la $place. Con un código nuevo continúa desde ahí, '
            'sin repetir lo anterior.',
      'pending_result' => 'Entregó la actividad. Falta calcular el resultado.',
      'completed' =>
        assignment.isScreening
            ? 'Prueba entregada. El resultado orientativo está en Historial.'
            : 'Actividad entregada: completó las ${assignment.expectedRounds} rondas.',
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final assignment = student.assignment;
    final open = assignment?.canOpen == true;
    final pending = assignment?.status == 'pending_result';
    final (activityIcon, activityColor) = learningActivityVisual(
      assignment?.activity,
    );
    final (statusColor, _) = AssignmentStatusPill.styleOf(assignment?.status);
    final hint = hintFor(assignment);
    final updated = assignment?.updatedAt;
    final codeUntil = assignment?.codeExpiresAt;
    final hasCode =
        open && codeUntil != null && codeUntil.isAfter(DateTime.now());
    final initial = student.name.trim().isEmpty
        ? '?'
        : student.name.trim().characters.first.toUpperCase();

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Container(
                  width: 46,
                  height: 46,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    gradient: AppColors.primaryGradient,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    initial,
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      student.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    if (assignment == null)
                      Text(
                        'Sin actividad asignada',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.textSecondary,
                        ),
                      )
                    else
                      Row(
                        children: [
                          Icon(activityIcon, size: 18, color: activityColor),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              assignment.activityName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colors.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              if (assignment != null) ...[
                const SizedBox(width: AppSpacing.sm),
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: AssignmentStatusPill(assignment: assignment),
                ),
              ],
              if (canMove || open)
                PopupMenuButton<VoidCallback>(
                  tooltip: 'Más opciones de ${student.name}',
                  enabled: !busy,
                  icon: Icon(
                    Icons.more_vert_rounded,
                    color: colors.textSecondary,
                  ),
                  onSelected: (action) => action(),
                  itemBuilder: (_) => [
                    if (canMove)
                      PopupMenuItem(
                        value: onMove,
                        child: const _MenuRow(
                          icon: Icons.meeting_room_outlined,
                          label: 'Cambiar aula',
                        ),
                      ),
                    if (open)
                      PopupMenuItem(
                        value: onCancel,
                        child: const _MenuRow(
                          icon: Icons.cancel_outlined,
                          label: 'Cancelar actividad',
                          color: AppColors.error,
                        ),
                      ),
                  ],
                ),
            ],
          ),
          if (assignment != null) ...[
            const SizedBox(height: AppSpacing.md),
            ClipRRect(
              borderRadius: AppRadius.pillAll,
              child: LinearProgressIndicator(
                value: assignment.progress,
                minHeight: 10,
                backgroundColor: colors.surfaceAlt,
                valueColor: AlwaysStoppedAnimation(statusColor),
                semanticsLabel: 'Avance de ${student.name}',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              '${assignment.completedRounds} de ${assignment.expectedRounds} '
              '${assignment.unit}'
              '${updated == null ? '' : ' · Último avance: ${formatLastUpdate(context, updated)}'}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (hint != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(hint, style: theme.textTheme.bodyMedium),
          ],
          if (hasCode) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.key_rounded, size: 16, color: AppColors.info),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Hay un código sin usar hasta las '
                    '${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(codeUntil), alwaysUse24HourFormat: true)}. '
                    'Si generas otro, ese deja de servir.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              if (open)
                AppButton(
                  label: assignment!.canResume
                      ? 'Retomar actividad'
                      : 'Iniciar actividad',
                  icon: assignment.canResume
                      ? Icons.play_circle_outline_rounded
                      : Icons.play_arrow_rounded,
                  onPressed: busy ? null : onOpen,
                ),
              if (pending)
                AppButton(
                  label: 'Consultar resultado',
                  icon: Icons.insights_rounded,
                  onPressed: busy ? null : onEvaluate,
                ),
              if (!open)
                AppButton(
                  label: assignment == null
                      ? 'Asignar actividad'
                      : 'Asignar otra actividad',
                  icon: Icons.add_task_rounded,
                  variant: pending
                      ? AppButtonVariant.outline
                      : AppButtonVariant.primary,
                  onPressed: busy ? null : onAssign,
                ),
              AppButton.outline(
                label: 'Historial',
                icon: Icons.history_rounded,
                onPressed: busy ? null : onHistory,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;

  const _MenuRow({required this.icon, required this.label, this.color});

  @override
  Widget build(BuildContext context) {
    final tint = color ?? context.colors.textPrimary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 20, color: tint),
        const SizedBox(width: AppSpacing.md),
        Text(label, style: TextStyle(color: tint)),
      ],
    );
  }
}
