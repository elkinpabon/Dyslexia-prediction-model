import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../controllers/screening_test_controller.dart';
import '../models/screening_phase.dart';
import 'instruction_panel.dart';
import 'phase_layout.dart';

/// Fase de dictado (tareas 24-31): escuchar una palabra y elegir su
/// escritura correcta entre 4 opciones ortográficas.
class DictationPhaseView extends StatelessWidget {
  final ScreeningTestController controller;

  const DictationPhaseView({super.key, required this.controller});

  static const double _optionsMaxWidth = 520;

  @override
  Widget build(BuildContext context) {
    final task = controller.taskState;
    final phase = ScreeningPhases.of(ScreeningPhase.dictation);
    final instruction = task['instruction'] as String;
    final options = task['options'] as List;
    final played = task['played'] == true;
    final playing = task['playing'] == true;

    final tiles = [
      for (final option in options)
        OptionTile(
          text: option as String,
          accent: phase.accent,
          fontSize: 30,
          width: double.infinity,
          onTap: played && !playing
              ? () => controller.handleDictationTap(option)
              : null,
        ),
    ];

    return PhaseLayout(
      prompt: InstructionPanel(
        icon: Icons.spellcheck_rounded,
        accent: phase.accent,
        text: instruction,
        action: AppButton(
          label: played ? 'Escuchar de nuevo' : 'Escuchar palabra',
          icon: Icons.volume_up_rounded,
          color: phase.accent,
          isLoading: playing,
          onPressed: playing ? null : controller.playDictationWord,
        ),
      ),
      answers: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _optionsMaxWidth),
        // En celular las cuatro palabras van de dos en dos para verse juntas.
        child: PhaseLayout.isCompact(context)
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < tiles.length; i += 2)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.xs,
                      ),
                      child: Row(
                        children: [
                          for (final tile in tiles.skip(i).take(2))
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.xs,
                                ),
                                child: tile,
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              )
            : Column(
                children: [
                  for (final tile in tiles)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xxxl,
                        vertical: AppSpacing.sm,
                      ),
                      child: tile,
                    ),
                ],
              ),
      ),
      help: PhaseHelpButton(
        helpText: phase.helpText,
        accent: phase.accent,
        onSpeak: controller.speakHelp,
      ),
    );
  }
}
