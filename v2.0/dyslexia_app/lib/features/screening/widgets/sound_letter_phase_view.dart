import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../controllers/screening_test_controller.dart';
import '../models/screening_phase.dart';
import 'instruction_panel.dart';

/// Fase auditiva (tareas 8-15): escuchar un sonido y elegir la letra
/// correspondiente entre 4 opciones grandes (2x2).
class SoundLetterPhaseView extends StatelessWidget {
  final ScreeningTestController controller;

  const SoundLetterPhaseView({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final task = controller.taskState;
    final phase = ScreeningPhases.of(ScreeningPhase.auditory);
    final instruction = task['instruction'] as String;
    final options = task['options'] as List<String>;
    final played = task['played'] == true;
    final playing = task['playing'] == true;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        InstructionPanel(
          icon: Icons.hearing_rounded,
          accent: phase.accent,
          text: instruction,
          action: AppButton(
            label: played ? 'Reproducir de nuevo' : 'Reproducir sonido',
            icon: Icons.volume_up_rounded,
            color: phase.accent,
            isLoading: playing,
            onPressed: playing ? null : controller.playAuditorySound,
          ),
        ),
        const SizedBox(height: AppSpacing.xxl),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            childAspectRatio: 1.4,
            crossAxisSpacing: AppSpacing.md,
            mainAxisSpacing: AppSpacing.md,
            children: [
              for (final letter in options)
                OptionTile(
                  text: letter,
                  accent: phase.accent,
                  fontSize: 52,
                  onTap: played && !playing
                      ? () => controller.handleAuditoryTap(letter)
                      : null,
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xxl),
        PhaseHelpButton(
          helpText: phase.helpText,
          accent: phase.accent,
          onSpeak: controller.speakHelp,
        ),
      ],
    );
  }
}
