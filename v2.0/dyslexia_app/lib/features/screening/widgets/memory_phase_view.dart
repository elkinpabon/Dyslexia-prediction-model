import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../controllers/screening_test_controller.dart';
import '../models/screening_phase.dart';
import '../models/screening_task_bank.dart';
import 'instruction_panel.dart';
import 'phase_layout.dart';
import 'letter_cell.dart';

/// Fase de memoria secuencial (tareas 16-23): observar una secuencia de
/// letras, memorizarla y reproducirla con el teclado.
class MemoryPhaseView extends StatelessWidget {
  final ScreeningTestController controller;

  const MemoryPhaseView({super.key, required this.controller});

  static const double _slotSize = 80;
  static const double _keyboardMaxWidth = 700;
  static const int _keyboardColumns = 9;

  @override
  Widget build(BuildContext context) {
    final task = controller.taskState;
    final memoryPhase = task['phase'] as String;
    // En celular la ayuda va junto a las casillas para dejar alto al teclado.
    final compact = PhaseLayout.isCompact(context);
    final help = PhaseHelpButton(
      helpText: ScreeningPhases.of(ScreeningPhase.memory).helpText,
      accent: ScreeningPhases.of(ScreeningPhase.memory).accent,
      onSpeak: controller.speakHelp,
    );

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (!compact) const SizedBox(height: AppSpacing.xxxl),
        AnimatedSwitcher(
          duration: AppMotion.base,
          switchInCurve: AppMotion.standard,
          child: switch (memoryPhase) {
            'showing' => _SequenceDisplay(
              key: const ValueKey('showing'),
              sequence: task['sequence'] as List<String>,
              showingIndex: task['showingIndex'] as int,
            ),
            'hidden' => const _HiddenIndicator(key: ValueKey('hidden')),
            _ => _ReproduceArea(
              key: const ValueKey('reproducing'),
              controller: controller,
              help: compact ? help : null,
            ),
          },
        ),
        if (!compact) ...[const SizedBox(height: AppSpacing.xxl), help],
      ],
    );
  }
}

/// Secuencia mostrándose: la letra activa se ilumina con el acento.
class _SequenceDisplay extends StatelessWidget {
  final List<String> sequence;
  final int showingIndex;

  const _SequenceDisplay({
    super.key,
    required this.sequence,
    required this.showingIndex,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final accent = ScreeningPhases.of(ScreeningPhase.memory).accent;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.lgAll,
        boxShadow: AppShadows.medium(accent),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(sequence.length, (index) {
          final isActive = index == showingIndex;
          final isPast = index < showingIndex;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: AnimatedContainer(
              duration: AppMotion.base,
              width: MemoryPhaseView._slotSize,
              height: MemoryPhaseView._slotSize,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isActive
                    ? accent
                    : isPast
                    ? accent.withValues(alpha: 0.18)
                    : colors.surfaceAlt,
                borderRadius: AppRadius.mdAll,
                border: Border.all(
                  color: isActive ? accent : colors.border,
                  width: isActive ? 3 : 1.6,
                ),
                boxShadow: isActive ? AppShadows.high(accent) : null,
              ),
              child: Text(
                isPast || isActive ? sequence[index].toUpperCase() : '?',
                style: TextStyle(
                  fontSize: 44,
                  fontWeight: FontWeight.w800,
                  color: isActive
                      ? Colors.white
                      : isPast
                      ? accent
                      : colors.textSecondary,
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// Pausa entre mostrar y reproducir.
class _HiddenIndicator extends StatelessWidget {
  const _HiddenIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    final accent = ScreeningPhases.of(ScreeningPhase.memory).accent;
    return Container(
      width: 160,
      height: 160,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        shape: BoxShape.circle,
      ),
      child: Icon(Icons.hourglass_empty_rounded, size: 72, color: accent),
    );
  }
}

/// Área de reproducción: casillas de entrada + teclado alfabético.
class _ReproduceArea extends StatelessWidget {
  final ScreeningTestController controller;

  /// Ayuda mostrada junto a las casillas (solo en celular).
  final Widget? help;

  const _ReproduceArea({super.key, required this.controller, this.help});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final accent = ScreeningPhases.of(ScreeningPhase.memory).accent;
    final task = controller.taskState;
    final sequence = task['sequence'] as List<String>;
    final userInput = task['userInput'] as List<String>;

    final slots = _slots(colors, accent, sequence, userInput);
    return Column(
      children: [
        if (help == null)
          slots
        else
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                slots,
                const SizedBox(width: AppSpacing.md),
                help!,
              ],
            ),
          ),
        SizedBox(height: help == null ? AppSpacing.xxl : AppSpacing.md),
        // Teclado alfabético completo (27 letras, 9 columnas).
        ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: MemoryPhaseView._keyboardMaxWidth,
          ),
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: MemoryPhaseView._keyboardColumns,
              childAspectRatio: 1,
              crossAxisSpacing: AppSpacing.xs,
              mainAxisSpacing: AppSpacing.xs,
            ),
            itemCount: ScreeningTaskBank.spanishAlphabet.length,
            itemBuilder: (context, index) {
              final letter = ScreeningTaskBank.spanishAlphabet[index];
              return LetterCell(
                text: letter.toUpperCase(),
                accent: accent,
                fontSize: 26,
                onTap: () => controller.handleMemoryInput(letter),
              );
            },
          ),
        ),
      ],
    );
  }

  /// Casillas con lo que el niño ha ingresado.
  Widget _slots(
    AppSemanticColors colors,
    Color accent,
    List<String> sequence,
    List<String> userInput,
  ) {
    return Container(
      padding: EdgeInsets.all(help == null ? AppSpacing.xxl : AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.lgAll,
        boxShadow: AppShadows.medium(accent),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(sequence.length, (index) {
          final hasInput = index < userInput.length;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: AnimatedContainer(
              duration: AppMotion.base,
              width: MemoryPhaseView._slotSize,
              height: MemoryPhaseView._slotSize,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: hasInput
                    ? accent.withValues(alpha: 0.15)
                    : colors.surfaceAlt,
                borderRadius: AppRadius.mdAll,
                border: Border.all(
                  color: hasInput ? accent : colors.border,
                  width: hasInput ? 2 : 1.6,
                ),
              ),
              child: Text(
                hasInput ? userInput[index].toUpperCase() : '',
                style: TextStyle(
                  fontSize: 44,
                  fontWeight: FontWeight.w800,
                  color: accent,
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
