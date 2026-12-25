import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';

/// Estructura común de las pantallas de actividad de juego:
/// cabecera con título y cronómetro, HUD de progreso de rondas
/// y área de juego expandida debajo.
///
/// La cabecera y el HUD ocupan poca altura y el [child] recibe todo el
/// espacio restante. En un celular horizontal ambos comparten una sola
/// fila: el alto es lo que falta y el juego lo necesita entero.
class ActivityShell extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Color accent;
  final int currentRound;
  final int totalRounds;
  final int elapsedSeconds;

  /// Chips extra del HUD (aciertos, errores…). Usa [HudChip].
  final List<Widget> hudChips;
  final Widget child;

  const ActivityShell({
    super.key,
    required this.title,
    this.subtitle,
    required this.accent,
    required this.currentRound,
    required this.totalRounds,
    required this.elapsedSeconds,
    this.hudChips = const [],
    required this.child,
  });

  /// Formatea segundos como mm:ss.
  static String formatTime(int seconds) {
    final minutes = seconds ~/ 60;
    final secs = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:'
        '${secs.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final timer = HudChip(
      icon: Icons.timer_rounded,
      label: formatTime(elapsedSeconds),
      color: accent,
    );
    if (context.isCompactLandscape) {
      return AppScaffold(
        accent: accent,
        body: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: Column(
            children: [
              ActivityTopBar(
                accent: accent,
                currentRound: currentRound,
                totalRounds: totalRounds,
                trailing: [timer, ...hudChips],
              ),
              const SizedBox(height: AppSpacing.sm),
              Expanded(child: child),
            ],
          ),
        ),
      );
    }
    return AppScaffold(
      accent: accent,
      body: Column(
        children: [
          ScreenHeader(
            title: title,
            subtitle: subtitle,
            accent: accent,
            trailing: timer,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxl),
            child: RoundProgressHud(
              currentRound: currentRound,
              totalRounds: totalRounds,
              accent: accent,
              trailing: hudChips,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xxl,
                0,
                AppSpacing.xxl,
                AppSpacing.lg,
              ),
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

/// Barra superior de un juego en una sola fila: salir, ronda, avance y
/// tiempo.
class ActivityTopBar extends StatelessWidget {
  final Color accent;
  final int currentRound;
  final int totalRounds;
  final List<Widget> trailing;

  const ActivityTopBar({
    super.key,
    required this.accent,
    required this.currentRound,
    required this.totalRounds,
    this.trailing = const [],
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Semantics(
          button: true,
          label: 'Salir del juego',
          child: TapScale(
            onTap: () => Navigator.of(context).maybePop(),
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: AppRadius.mdAll,
              ),
              child: Icon(Icons.arrow_back_rounded, color: accent),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: RoundProgressHud(
            currentRound: currentRound,
            totalRounds: totalRounds,
            accent: accent,
            // En celular no hay alto para partir el HUD en dos filas.
            rowBreakpoint: context.isCompactLandscape ? 0 : 680,
            trailing: trailing,
          ),
        ),
      ],
    );
  }
}
