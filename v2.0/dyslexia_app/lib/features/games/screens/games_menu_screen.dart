import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/services/db/practice_progress_service.dart';
import '../../../shared/widgets/widgets.dart';
import '../../../shared/widgets/feedback/teacher_help_button.dart';
import '../practice_game.dart';
import '../widgets/activity_card.dart';
import '../widgets/recent_activities.dart';

/// Juegos de práctica libre: no generan predicciones de dislexia.
class GamesMenuScreen extends StatefulWidget {
  final String userId;
  final String childId;

  const GamesMenuScreen({
    super.key,
    required this.userId,
    required this.childId,
  });

  @override
  State<GamesMenuScreen> createState() => _GamesMenuScreenState();
}

class _GamesMenuScreenState extends State<GamesMenuScreen> {
  List<PracticeProgress> _progress = [];
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    PracticeProgressService.changes.addListener(_loadProgress);
    _loadProgress();
  }

  @override
  void dispose() {
    PracticeProgressService.changes.removeListener(_loadProgress);
    super.dispose();
  }

  Future<void> _loadProgress() async {
    try {
      final progress = await const PracticeProgressService().listFor(
        widget.userId,
        widget.childId,
      );
      if (mounted) setState(() => _progress = progress);
    } catch (_) {
      if (mounted) {
        AppSnackbar.warning(context, 'No se pudo leer el avance guardado.');
      }
    }
  }

  Future<void> _play(PracticeGame game) async {
    if (_opening) return;
    _opening = true;
    try {
      await game.play(context, widget.userId, widget.childId);
      if (mounted) await _loadProgress();
    } catch (_) {
      if (mounted) AppSnackbar.error(context, 'No se pudo abrir la actividad.');
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final drafts = {
      for (final draft in _progress) PracticeGame.fromProgress(draft): draft,
    };
    return AppScaffold(
      accent: AppColors.info,
      background: const KidsBackdrop(accent: AppColors.info),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ScreenHeader(
            title: 'Juegos de práctica',
            subtitle: 'Actividades lúdicas · sin resultado de cribado',
            accent: AppColors.info,
            trailing: TeacherHelpButton(topic: TeacherHelp.practice),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: AppSpacing.screen,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final cardWidth = width >= 680
                      ? (width - AppSpacing.lg) / 2
                      : width;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _MascotGreeting(),
                      const SizedBox(height: AppSpacing.lg),
                      Wrap(
                        spacing: AppSpacing.lg,
                        runSpacing: AppSpacing.lg,
                        children: [
                          for (final game in PracticeGame.values)
                            SizedBox(
                              width: cardWidth,
                              child: ActivityCard(
                                title: game.title,
                                subtitle: drafts[game] == null
                                    ? '${PracticeGame.totalRounds} rondas'
                                    : '${drafts[game]!.rounds.length} de ${PracticeGame.totalRounds} rondas guardadas',
                                description: game.description,
                                icon: game.icon,
                                color: game.color,
                                actionLabel: switch (drafts[game]
                                    ?.rounds
                                    .length) {
                                  null => 'Jugar',
                                  PracticeGame.totalRounds => 'Ver resultados',
                                  _ => 'Continuar',
                                },
                                onTap: () => _play(game),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xxl),
                      RecentActivities(
                        entries: RecentActivityEntry.forPractice(
                          _progress,
                          _play,
                        ).toList(),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Saludo de la mascota al abrir el menú: invita a elegir un juego.
class _MascotGreeting extends StatelessWidget {
  const _MascotGreeting();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final compact = context.isCompactLandscape;
    return FadeSlideIn(
      child: Row(
        children: [
          KidsMascot(size: compact ? 84 : 132, mood: MascotMood.cheer),
          const SizedBox(width: AppSpacing.sm),
          Flexible(
            child: MascotBubble(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '¡Hola! Soy Lumi',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    '¿A qué jugamos hoy? Toca un juego para empezar.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: context.colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
