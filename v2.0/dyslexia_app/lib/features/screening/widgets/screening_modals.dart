import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/services/audio/audio_service.dart';
import '../../../shared/widgets/widgets.dart';
import '../models/screening_phase.dart';

/// Modales del test de cribado, rediseñados con el design system
/// (showAppDialog/AppDialog) pero con el MISMO flujo que los originales:
/// transición en blanco → instrucciones (solo al inicio de fase) →
/// cuenta regresiva de preparación.
abstract final class ScreeningModals {
  /// Pantalla en blanco de transición entre fases (500 ms + frame extra).
  static Future<void> showBlankTransition(
    BuildContext context, {
    Duration duration = const Duration(milliseconds: 500),
  }) async {
    if (!context.mounted) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      useSafeArea: false,
      builder: (dialogContext) => _BlankTransition(duration: duration),
    );

    // Esperar un frame adicional para garantizar cierre completo.
    await Future.delayed(const Duration(milliseconds: 50));
  }

  /// Modal de instrucciones de la fase: reproduce la locución al abrirse,
  /// permite re-escucharla y detiene el TTS al cerrarse.
  static Future<void> showActivityInstructions(
    BuildContext context,
    AudioService audioService, {
    required int activityNumber,
    required ScreeningPhaseConfig phase,
  }) async {
    if (!context.mounted) return;

    await showAppDialog<void>(
      context: context,
      dismissible: false,
      builder: (dialogContext) => _InstructionsDialog(
        activityNumber: activityNumber,
        phase: phase,
        audioService: audioService,
      ),
    );
  }

  /// Modal "¿Estás listo?" con cuenta regresiva de 3 segundos.
  ///
  /// Igual que el original: el botón se habilita al terminar la cuenta y
  /// el diálogo se autocierra a los 10 segundos para evitar bloqueos.
  static Future<bool> showReadyCountdown(BuildContext context) async {
    bool shouldContinue = false;
    if (!context.mounted) return false;

    try {
      await showAppDialog<void>(
        context: context,
        dismissible: false,
        builder: (dialogContext) => _ReadyCountdownDialog(
          onContinue: () {
            shouldContinue = true;
            Navigator.pop(dialogContext);
          },
        ),
      ).timeout(
        const Duration(seconds: 10),
        onTimeout: () {
          if (context.mounted) Navigator.pop(context);
        },
      );
    } catch (e) {
      debugPrint('Error en modal de cuenta regresiva: $e');
    }

    return shouldContinue;
  }

  /// Confirmación al intentar salir del test (el progreso se conserva).
  static Future<bool> confirmExit(BuildContext context) {
    return showAppConfirmDialog(
      context,
      title: '¿Quieres salir?',
      message:
          'Si sales ahora, la prueba se pausará. Podrás continuar '
          'desde Actividades recientes durante las próximas 24 horas.',
      confirmLabel: 'Salir',
      cancelLabel: 'Cancelar',
      icon: Icons.logout_rounded,
      destructive: true,
    );
  }

  /// Ofrece continuar un test interrumpido (o empezar de nuevo).
  static Future<bool?> confirmResume(
    BuildContext context, {
    required int completedTasks,
    required int totalTasks,
  }) {
    return showAppDialog<bool>(
      context: context,
      builder: (dialogContext) => AppDialog(
        title: 'Prueba sin terminar',
        message: '$completedTasks de $totalTasks tareas completadas.',
        icon: Icons.restore_rounded,
        actions: [
          AppButton.outline(
            label: 'Empezar de nuevo',
            onPressed: () => Navigator.pop(dialogContext, false),
          ),
          AppButton(
            label: 'Continuar',
            onPressed: () => Navigator.pop(dialogContext, true),
          ),
        ],
      ),
    );
  }
}

/// Pantalla en blanco que se cierra sola tras [duration].
class _BlankTransition extends StatefulWidget {
  final Duration duration;

  const _BlankTransition({required this.duration});

  @override
  State<_BlankTransition> createState() => _BlankTransitionState();
}

class _BlankTransitionState extends State<_BlankTransition> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.duration, () {
      if (mounted) Navigator.of(context).pop();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: context.colors.background,
        body: const SizedBox.expand(),
      ),
    );
  }
}

/// Instrucciones de la fase con audio automático y botón de re-escucha.
class _InstructionsDialog extends StatefulWidget {
  final int activityNumber;
  final ScreeningPhaseConfig phase;
  final AudioService audioService;

  const _InstructionsDialog({
    required this.activityNumber,
    required this.phase,
    required this.audioService,
  });

  @override
  State<_InstructionsDialog> createState() => _InstructionsDialogState();
}

class _InstructionsDialogState extends State<_InstructionsDialog> {
  final _voiceOwner = Object();
  bool _reading = false;

  Future<void> _read() async {
    if (_reading) return;
    setState(() => _reading = true);
    try {
      await widget.audioService.speak(
        widget.phase.introVoice,
        owner: _voiceOwner,
      );
    } finally {
      if (mounted) setState(() => _reading = false);
    }
  }

  @override
  void initState() {
    super.initState();
    // Reproducir la locución automáticamente al abrir el modal.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _read();
    });
  }

  @override
  void dispose() {
    // Detener el audio cuando se cierre el modal.
    widget.audioService.stopSpeaking(owner: _voiceOwner);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final phase = widget.phase;
    return AppDialog(
      icon: phase.icon,
      iconColor: phase.accent,
      title: phase.introTitle,
      message: phase.introDetail,
      content: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: phase.accent.withValues(alpha: 0.12),
          borderRadius: AppRadius.pillAll,
        ),
        child: Text(
          'Tarea ${widget.activityNumber + 1} de ${ScreeningPhases.totalTasks}',
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: phase.accent,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      actions: [
        AppButton.outline(
          label: 'Escuchar',
          icon: Icons.volume_up_rounded,
          color: phase.accent,
          isLoading: _reading,
          onPressed: _reading ? null : _read,
        ),
        AppButton(
          label: 'Empezar',
          icon: Icons.play_arrow_rounded,
          color: phase.accent,
          onPressed: () async {
            await widget.audioService.stopSpeaking(owner: _voiceOwner);
            if (context.mounted) Navigator.pop(context);
          },
        ),
      ],
    );
  }
}

/// Cuenta regresiva de 3 segundos antes de habilitar "Continuar".
class _ReadyCountdownDialog extends StatefulWidget {
  final VoidCallback onContinue;

  const _ReadyCountdownDialog({required this.onContinue});

  @override
  State<_ReadyCountdownDialog> createState() => _ReadyCountdownDialogState();
}

class _ReadyCountdownDialogState extends State<_ReadyCountdownDialog>
    with SingleTickerProviderStateMixin {
  static const int _countdownSeconds = 3;

  late final AnimationController _timerController;
  int _remainingSeconds = _countdownSeconds;
  bool _canContinue = false;

  @override
  void initState() {
    super.initState();
    _timerController = AnimationController(
      duration: const Duration(seconds: _countdownSeconds),
      vsync: this,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startCountdown();
    });
  }

  void _startCountdown() {
    _timerController.addListener(() {
      final remaining = (_countdownSeconds * (1 - _timerController.value))
          .ceil();
      if (remaining != _remainingSeconds) {
        setState(() => _remainingSeconds = remaining);
      }
    });
    _timerController.forward().then((_) {
      if (mounted) setState(() => _canContinue = true);
    });
  }

  @override
  void dispose() {
    _timerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = _canContinue ? AppColors.success : AppColors.screening;
    return AppDialog(
      icon: Icons.rocket_launch_rounded,
      iconColor: AppColors.screening,
      title: '¿Estás listo?',
      content: SizedBox(
        width: 120,
        height: 120,
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: 120,
              height: 120,
              child: AnimatedBuilder(
                animation: _timerController,
                builder: (context, _) => CircularProgressIndicator(
                  value: _timerController.value,
                  strokeWidth: 8,
                  valueColor: AlwaysStoppedAnimation<Color>(accent),
                  backgroundColor: accent.withValues(alpha: 0.15),
                ),
              ),
            ),
            AnimatedSwitcher(
              duration: AppMotion.base,
              switchInCurve: AppMotion.playful,
              child: _canContinue
                  ? const Icon(
                      Icons.check_rounded,
                      key: ValueKey('ready'),
                      size: 56,
                      color: AppColors.success,
                    )
                  : Text(
                      '$_remainingSeconds',
                      key: ValueKey(_remainingSeconds),
                      style: Theme.of(context).textTheme.displayMedium
                          ?.copyWith(
                            color: AppColors.screening,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
            ),
          ],
        ),
      ),
      actions: [
        AppButton(
          label: 'Continuar',
          icon: Icons.play_arrow_rounded,
          color: AppColors.success,
          size: AppButtonSize.large,
          onPressed: _canContinue
              ? () {
                  _timerController.stop();
                  widget.onContinue();
                }
              : null,
        ),
      ],
    );
  }
}
