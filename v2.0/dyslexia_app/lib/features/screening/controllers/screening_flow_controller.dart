import 'dart:async';
import 'package:flutter/material.dart';

import '../../../data/services/audio/audio_service.dart';
import '../models/screening_phase.dart';
import '../widgets/screening_modals.dart';

/// Orquestador del flujo de modales entre fases del test de cribado.
///
/// Reproduce EXACTAMENTE la secuencia del original:
/// 1. Pantalla en blanco de transición (500 ms).
/// 2. Modal de instrucciones con TTS (solo si es la primera tarea del tipo).
/// 3. Modal "¿Estás listo?" con cuenta regresiva (autocierre a los 10 s).
class ScreeningFlowController {
  final BuildContext context;
  final AudioService audioService;

  ScreeningFlowController(this.context, {AudioService? audioService})
    : audioService = audioService ?? AudioService();

  /// Ejecuta la introducción completa de una fase.
  Future<void> runPhaseIntro({
    required int activityNumber,
    required ScreeningPhaseConfig phase,
    required bool showInstructions,
  }) async {
    if (showInstructions) unawaited(audioService.prepare(phase.introVoice));
    // Mostrar pantalla en blanco (transición).
    await ScreeningModals.showBlankTransition(context);
    if (!context.mounted) return;

    // Instrucciones SOLO si es la primera tarea del tipo de actividad.
    if (showInstructions) {
      await ScreeningModals.showActivityInstructions(
        context,
        audioService,
        activityNumber: activityNumber,
        phase: phase,
      );
      if (!context.mounted) return;
    }

    // Modal con cuenta regresiva antes de empezar.
    final shouldContinue = await ScreeningModals.showReadyCountdown(context);
    if (!shouldContinue) {
      debugPrint('Usuario no presionó continuar');
    }
  }
}
