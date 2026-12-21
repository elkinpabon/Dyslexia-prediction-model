import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/services/db/practice_progress_service.dart';
import '../../../shared/widgets/widgets.dart';
import '../practice_game.dart';

class RecentActivityEntry {
  final String title;
  final String detail;
  final String action;
  final IconData icon;
  final DateTime savedAt;
  final VoidCallback onOpen;

  const RecentActivityEntry({
    required this.title,
    required this.detail,
    required this.action,
    required this.icon,
    required this.savedAt,
    required this.onOpen,
  });

  static Iterable<RecentActivityEntry> forPractice(
    List<PracticeProgress> progress,
    ValueChanged<PracticeGame> onOpen,
  ) sync* {
    for (final draft in progress) {
      final game = PracticeGame.fromProgress(draft);
      if (game == null) continue;
      final count = draft.rounds.length;
      yield RecentActivityEntry(
        title: game.title,
        detail:
            'Práctica lúdica · $count de ${PracticeGame.totalRounds} rondas',
        action: count == PracticeGame.totalRounds
            ? 'Ver resultados'
            : 'Continuar',
        icon: game.icon,
        savedAt: draft.savedAt,
        onOpen: () => onOpen(game),
      );
    }
  }
}

class RecentActivities extends StatelessWidget {
  final List<RecentActivityEntry> entries;
  final String emptyMessage;

  const RecentActivities({
    super.key,
    required this.entries,
    this.emptyMessage = 'Las partidas sin terminar aparecerán aquí.',
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final ordered = [...entries]
      ..sort((a, b) => b.savedAt.compareTo(a.savedAt));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        Semantics(
          header: true,
          child: Text(
            'Actividades recientes',
            style: theme.textTheme.titleLarge,
          ),
        ),
        Text(
          ordered.isEmpty
              ? emptyMessage
              : 'Retoma el avance guardado en este dispositivo. '
                    'Las rondas que quedaron a medias se repiten.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        for (final entry in ordered)
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(entry.icon, color: colors.primary),
              title: Text(entry.title),
              subtitle: Text(entry.detail),
              trailing: TextButton(
                onPressed: entry.onOpen,
                child: Text(entry.action),
              ),
            ),
          ),
      ],
    );
  }
}
