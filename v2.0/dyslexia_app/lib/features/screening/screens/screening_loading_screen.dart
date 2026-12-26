import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/services/audio/audio_service.dart';
import '../../../shared/widgets/widgets.dart';
import '../models/lumi_script.dart';
import '../widgets/phase_scene.dart';
import 'screening_welcome_screen.dart';

/// Espera breve mientras se descarga el saludo, para que Lumi hable en cuanto
/// aparezca. Sin conexión continúa igual: todo está también por escrito.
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
  static const Duration _minimum = Duration(milliseconds: 900);
  static const Duration _maximum = Duration(seconds: 6);

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  Future<void> _prepare() async {
    await Future.wait([
      Future<void>.delayed(_minimum),
      AudioService()
          .prepare(LumiScript.greeting)
          .timeout(_maximum, onTimeout: () {}),
    ]);
    if (!mounted) return;
    context.replaceScreen(
      ScreeningWelcomeScreen(userId: widget.userId, childId: widget.childId),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PhaseScene(
        accent: AppColors.primary,
        child: SafeArea(
          child: FitToScreen(
            child: Column(
              children: [
                const KidsMascot(size: 200, mood: MascotMood.cheer),
                const SizedBox(height: AppSpacing.xxl),
                Text(
                  'Lumi ya viene…',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: AppSpacing.xxl),
                SizedBox(
                  width: 240,
                  child: LinearProgressIndicator(
                    minHeight: 10,
                    borderRadius: AppRadius.pillAll,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
