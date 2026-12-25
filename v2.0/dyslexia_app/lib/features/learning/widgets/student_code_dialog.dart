import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../models/learning_dashboard.dart';

/// Muestra el código con el que el estudiante inicia o retoma su actividad.
///
/// Devuelve `true` si el adulto decide usar este mismo dispositivo.
Future<bool?> showStudentCodeDialog(
  BuildContext context, {
  required LearningStudent student,
  required LearningAssignment assignment,
  required StudentCode code,
}) => showAppDialog<bool>(
  context: context,
  builder: (_) =>
      StudentCodeDialog(student: student, assignment: assignment, code: code),
);

class StudentCodeDialog extends StatefulWidget {
  final LearningStudent student;
  final LearningAssignment assignment;
  final StudentCode code;

  const StudentCodeDialog({
    super.key,
    required this.student,
    required this.assignment,
    required this.code,
  });

  @override
  State<StudentCodeDialog> createState() => _StudentCodeDialogState();
}

class _StudentCodeDialogState extends State<StudentCodeDialog> {
  Timer? _clock;
  Timer? _copiedReset;
  bool _copied = false;

  @override
  void initState() {
    super.initState();
    if (widget.code.expiresAt != null) {
      _clock = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
        if (_remaining == Duration.zero) _clock?.cancel();
      });
    }
  }

  @override
  void dispose() {
    _clock?.cancel();
    _copiedReset?.cancel();
    super.dispose();
  }

  /// Tiempo de validez que le queda al código; `null` si no se conoce.
  Duration? get _remaining {
    final expires = widget.code.expiresAt;
    if (expires == null) return null;
    final left = expires.difference(DateTime.now());
    return left.isNegative ? Duration.zero : left;
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.code.code));
    if (!mounted) return;
    setState(() => _copied = true);
    _copiedReset?.cancel();
    _copiedReset = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final compact = context.isCompactLandscape;
    final assignment = widget.assignment;
    final resuming = assignment.canResume && assignment.completedRounds > 0;
    final remaining = _remaining;
    final expired = remaining == Duration.zero;
    final unit = assignment.isScreening ? 'tarea' : 'ronda';

    final who = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DialogHeading(
          icon: resuming
              ? Icons.play_circle_outline_rounded
              : Icons.play_arrow_rounded,
          color: AppColors.primary,
          title: resuming ? 'Retomar actividad' : 'Iniciar actividad',
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          '${widget.student.name} · ${assignment.activityName}',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          resuming
              ? 'Continúa en la $unit ${assignment.nextRound} de '
                    '${assignment.expectedRounds}. Lo anterior ya está guardado.'
              : 'Empieza desde la primera $unit de '
                    '${assignment.expectedRounds}.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.textSecondary,
          ),
        ),
      ],
    );

    final code = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Código del estudiante',
          style: theme.textTheme.labelLarge?.copyWith(
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Semantics(
          label: 'Código ${widget.code.code.split('').join(' ')}',
          child: ExcludeSemantics(
            child: Opacity(
              opacity: expired ? 0.4 : 1,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final digit in widget.code.code.split(''))
                    Container(
                      width: compact ? 48 : 58,
                      height: compact ? 56 : 70,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.10),
                        borderRadius: AppRadius.mdAll,
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.45),
                          width: 1.6,
                        ),
                      ),
                      child: Text(
                        digit,
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              expired ? Icons.timer_off_outlined : Icons.timer_outlined,
              size: 18,
              color: expired ? AppColors.error : colors.textSecondary,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                expired
                    ? 'El código venció. Cierra y genera otro.'
                    : remaining == null
                    ? 'Vence en 10 minutos · sirve una sola vez'
                    : 'Vence en ${remaining.inMinutes}:'
                          '${(remaining.inSeconds % 60).toString().padLeft(2, '0')}'
                          ' · sirve una sola vez',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: expired ? AppColors.error : colors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ],
    );

    final otherDevice = Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.surfaceAlt,
        borderRadius: AppRadius.mdAll,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.devices_other_rounded, size: 20, color: AppColors.info),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'En otro dispositivo: abre DyslexiaApp, toca «Soy estudiante» '
              'y escribe este código.',
              style: theme.textTheme.bodySmall?.copyWith(height: 1.35),
            ),
          ),
        ],
      ),
    );

    final close = AppButton.ghost(
      label: 'Cerrar',
      expanded: true,
      onPressed: () => Navigator.pop(context),
    );
    final copy = AppButton.outline(
      label: _copied ? 'Copiado' : 'Copiar código',
      icon: _copied ? Icons.check_rounded : Icons.copy_rounded,
      expanded: true,
      onPressed: expired ? null : _copy,
    );
    final useHere = AppButton(
      label: 'Usar este dispositivo',
      icon: Icons.tablet_android_rounded,
      expanded: true,
      onPressed: expired ? null : () => Navigator.pop(context, true),
    );

    return DialogFrame(
      maxWidth: 520,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (compact)
            Row(
              children: [
                Expanded(child: who),
                const SizedBox(width: AppSpacing.lg),
                code,
              ],
            )
          else ...[
            who,
            const SizedBox(height: AppSpacing.xl),
            Center(child: code),
          ],
          SizedBox(height: compact ? AppSpacing.md : AppSpacing.lg),
          otherDevice,
        ],
      ),
      // La acción principal va primero; en un celular horizontal las tres
      // caben en una fila y no le quitan alto al código.
      actions: compact
          ? Row(
              children: [
                Expanded(flex: 3, child: close),
                const SizedBox(width: AppSpacing.sm),
                Expanded(flex: 5, child: copy),
                const SizedBox(width: AppSpacing.sm),
                Expanded(flex: 7, child: useHere),
              ],
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                useHere,
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(child: copy),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(child: close),
                  ],
                ),
              ],
            ),
    );
  }
}
