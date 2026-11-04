import 'dart:async';
import 'package:flutter/material.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../../../data/services/audio/audio_service.dart';
import '../models/screening_phase.dart';
import 'screening_welcome_screen.dart';

/// Preparación visual del cribado y precarga de su primera instrucción de voz.
///
/// Misma clase y firma que la original: home la invoca con
/// `ScreeningTestLoadingScreen(userId: ..., childId: ...)`.
class ScreeningTestLoadingScreen extends StatefulWidget {
  final String userId;
  final String childId;

  const ScreeningTestLoadingScreen({
    super.key,
    required this.userId,
    required this.childId,
  });

  @override
  State<ScreeningTestLoadingScreen> createState() =>
      _ScreeningTestLoadingScreenState();
}

class _ScreeningTestLoadingScreenState
    extends State<ScreeningTestLoadingScreen> {
  static const int _totalSteps = 8; // 7 actividades + bienvenida
  static const Duration _stepDelay = Duration(milliseconds: 200);
  static const Duration _finalPause = Duration(milliseconds: 300);
  static const Duration _navigateDelay = Duration(milliseconds: 500);

  int _progressSteps = 0;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    unawaited(AudioService().prepare(ScreeningPhases.all.first.introVoice));
    _runSimulatedLoading();
  }

  /// Simula carga rápida sin consumir API (mismos tiempos que el original).
  Future<void> _runSimulatedLoading() async {
    try {
      for (int i = 0; i < _totalSteps; i++) {
        if (!mounted) return;
        setState(() => _progressSteps = i + 1);
        await Future.delayed(_stepDelay);
      }
      await Future.delayed(_finalPause);

      // Pequeña pausa final y navegación a la bienvenida.
      await Future.delayed(_navigateDelay);
      if (!mounted) return;
      context.replaceScreen(
        ScreeningWelcomeScreen(userId: widget.userId, childId: widget.childId),
      );
    } catch (e) {
      debugPrint('Error durante la carga simulada: $e');
      if (mounted) setState(() => _hasError = true);
    }
  }

  void _retry() {
    setState(() {
      _hasError = false;
      _progressSteps = 0;
    });
    _runSimulatedLoading();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppColors.screeningGradient),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: AppSpacing.screen,
              child: _hasError ? _buildError() : _buildLoading(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoading() {
    final onGradient = Colors.white;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 520),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FadeSlideIn(
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: onGradient.withValues(alpha: 0.2),
                border: Border.all(color: onGradient, width: 3),
              ),
              child: Icon(
                Icons.psychology_rounded,
                size: 64,
                color: onGradient,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xxxl),
          Text(
            'Preparando Prueba',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              color: onGradient,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Estamos cargando todas las actividades para una experiencia sin interrupciones...',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: onGradient.withValues(alpha: 0.9),
              height: 1.5,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xxxl),
          AnimatedProgressBar(
            value: _progressSteps / _totalSteps,
            color: onGradient,
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            '$_progressSteps de $_totalSteps actividades cargadas',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: onGradient.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.error_outline_rounded, size: 72, color: Colors.white),
        const SizedBox(height: AppSpacing.xxl),
        Text(
          'Error al cargar',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppSpacing.xxxl),
        AppButton(
          label: 'Reintentar',
          icon: Icons.refresh_rounded,
          color: AppColors.success,
          onPressed: _retry,
        ),
      ],
    );
  }
}
