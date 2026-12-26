import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/services/db/practice_progress_service.dart';
import '../../../shared/widgets/widgets.dart';
import '../practice_game.dart';

/// Una prueba o un juego con avance guardado.
class RecentActivityEntry {
  final String title;
  final int done;
  final int total;

  /// Nombre de cada paso: «rondas» o «tareas».
  final String unit;
  final IconData icon;
  final Color color;
  final DateTime savedAt;
  final VoidCallback onOpen;

  const RecentActivityEntry({
    required this.title,
    required this.done,
    required this.total,
    required this.unit,
    required this.icon,
    required this.color,
    required this.savedAt,
    required this.onOpen,
  });

  String get detail => '$done de $total $unit';
  String get action => done == total ? 'Ver resultados' : 'Continuar';

  static Iterable<RecentActivityEntry> forPractice(
    List<PracticeProgress> progress,
    ValueChanged<PracticeGame> onOpen,
  ) sync* {
    for (final draft in progress) {
      final game = PracticeGame.fromProgress(draft);
      // Abrir un juego sin jugar ninguna ronda no lo deja a medias.
      if (game == null || draft.rounds.isEmpty) continue;
      yield RecentActivityEntry(
        title: game.title,
        done: draft.rounds.length,
        total: PracticeGame.totalRounds,
        unit: 'rondas',
        icon: game.icon,
        color: game.color,
        savedAt: draft.savedAt,
        onOpen: () => onOpen(game),
      );
    }
  }
}

/// Panel con lo que quedó a medias, de lo más reciente a lo más antiguo.
class RecentActivities extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color accent;
  final List<RecentActivityEntry> entries;
  final String emptyMessage;

  const RecentActivities({
    super.key,
    required this.entries,
    this.title = 'Juegos sin terminar',
    this.icon = Icons.sports_esports_rounded,
    this.accent = AppColors.secondaryDark,
    this.emptyMessage = 'No hay ningún juego a medias.',
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final ordered = [...entries]
      ..sort((a, b) => b.savedAt.compareTo(a.savedAt));
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          accent.withValues(alpha: dark ? 0.16 : 0.08),
          context.colors.surface,
        ),
        borderRadius: AppRadius.xlAll,
        border: Border.all(color: accent.withValues(alpha: 0.28), width: 1.6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: Colors.white, size: 24),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (ordered.isEmpty)
            Row(
              children: [
                const KidsMascot(size: 56),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    emptyMessage,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: context.colors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          for (final entry in ordered) _RecentTile(entry: entry),
        ],
      ),
    );
  }
}

class _RecentTile extends StatelessWidget {
  final RecentActivityEntry entry;

  const _RecentTile({required this.entry});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: AppColors.gradientOf(entry.color),
                  borderRadius: AppRadius.mdAll,
                ),
                child: Icon(entry.icon, color: Colors.white, size: 26),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      entry.detail,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: context.colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          AnimatedProgressBar(
            value: entry.total == 0 ? 0 : entry.done / entry.total,
            color: entry.color,
            height: 10,
          ),
          PlayButton(
            label: entry.action,
            height: 56,
            // Más oscuro que el color del juego: el texto blanco se lee bien.
            color: Color.lerp(entry.color, Colors.black, 0.28)!,
            foreground: Colors.white,
            onPressed: entry.onOpen,
          ),
        ],
      ),
    );
  }
}
