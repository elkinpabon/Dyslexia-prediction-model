import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../controllers/screening_test_controller.dart';
import '../models/screening_task_bank.dart';
import 'instruction_panel.dart';
import 'letter_cell.dart';
import 'letter_train.dart';
import 'phase_layout.dart';

/// Fase de memoria secuencial (tareas 11-15): un tren trae letras una por
/// una; después el niño las toca en el mismo orden.
class MemoryPhaseView extends StatelessWidget {
  final ScreeningTestController controller;

  const MemoryPhaseView({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final task = controller.taskState;
    final sequence = task['sequence'] as List<String>;
    final input = task['userInput'] as List<String>;
    final showing = task['showingIndex'] as int;
    final step = task['phase'] as String;
    final compact = PhaseLayout.isCompact(context);
    final help = PhaseHelpButton(controller: controller);

    if (step != 'reproducing') {
      return PhaseLayout(
        gap: AppSpacing.huge,
        prompt: InstructionPanel(controller: controller),
        answers: FittedBox(
          fit: BoxFit.scaleDown,
          child: LetterTrain(
            accent: controller.phase.accent,
            wagon: compact ? 64 : 116,
            active: step == 'showing' ? showing : null,
            letters: [
              for (final (index, letter) in sequence.indexed)
                step == 'showing' && index <= showing ? letter : null,
            ],
          ),
        ),
      );
    }

    final train = LetterTrain(
      accent: controller.phase.accent,
      wagon: compact ? 52 : 92,
      letters: [
        for (var index = 0; index < sequence.length; index++)
          index < input.length ? input[index] : null,
      ],
    );
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (compact)
          // En celular todo va en una fila para dejar alto a las letras.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TalkingLumi(size: 64, onTap: controller.speakHelp),
                const SizedBox(width: AppSpacing.md),
                train,
                help,
              ],
            ),
          )
        else ...[
          InstructionPanel(controller: controller),
          const SizedBox(height: AppSpacing.md),
          train,
        ],
        SizedBox(height: compact ? AppSpacing.xs : AppSpacing.lg),
        _LetterBoard(controller: controller),
        if (!compact) ...[const SizedBox(height: AppSpacing.sm), help],
      ],
    );
  }
}

/// Las 27 letras del alfabeto español, siempre en el mismo orden.
class _LetterBoard extends StatelessWidget {
  final ScreeningTestController controller;

  const _LetterBoard({required this.controller});

  static const int _columns = 9;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: GridView.builder(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: _columns,
          crossAxisSpacing: 6,
          mainAxisSpacing: 6,
          childAspectRatio: 1.06,
        ),
        itemCount: ScreeningTaskBank.spanishAlphabet.length,
        itemBuilder: (context, index) {
          final letter = ScreeningTaskBank.spanishAlphabet[index];
          return LetterCell(
            text: letter.toUpperCase(),
            accent: controller.phase.accent,
            fontSize: 32,
            onTap: () => controller.handleMemoryInput(letter),
          );
        },
      ),
    );
  }
}
