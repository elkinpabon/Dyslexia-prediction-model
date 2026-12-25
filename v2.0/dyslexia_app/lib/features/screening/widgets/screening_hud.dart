import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../models/screening_phase.dart';

/// HUD del test de cribado: progreso global (tarea X de 32), chip de la
/// fase actual y cronómetro de sesión.
///
/// El cronómetro escucha un [ValueNotifier], por lo que cada tick SOLO
/// reconstruye su chip, nunca el resto del HUD ni el árbol del test.
class ScreeningHud extends StatelessWidget {
  /// Índice 0-based de la mini-tarea actual.
  final int currentTask;
  final ScreeningPhaseConfig phase;
  final ValueNotifier<int> elapsedSeconds;

  /// Sin márgenes propios: para compartir fila con el botón de salir.
  final bool dense;

  const ScreeningHud({
    super.key,
    required this.currentTask,
    required this.phase,
    required this.elapsedSeconds,
    this.dense = false,
  });

  String _formatTime(int seconds) {
    final minutes = seconds ~/ 60;
    final rest = seconds % 60;
    return '$minutes:${rest.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: dense
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(
              horizontal: AppSpacing.xxl,
              vertical: AppSpacing.sm,
            ),
      child: RoundProgressHud(
        currentRound: currentTask + 1,
        totalRounds: ScreeningPhases.totalTasks,
        accent: AppColors.screening,
        unit: 'Tarea',
        rowBreakpoint: dense ? 620 : 680,
        trailing: [
          HudChip(icon: phase.icon, label: phase.hudLabel, color: phase.accent),
          ValueListenableBuilder<int>(
            valueListenable: elapsedSeconds,
            builder: (context, seconds, _) => HudChip(
              icon: Icons.timer_rounded,
              label: _formatTime(seconds),
              color: AppColors.screening,
            ),
          ),
        ],
      ),
    );
  }
}
