import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/round_data.dart';
import '../../../shared/widgets/widgets.dart';

/// Detalle por ronda: toques, aciertos, fallos y barra de precisión.
///
/// Con [collapsible] empieza plegado: las 32 tareas del cribado ocupan
/// varias pantallas y no deben separar al adulto de la conclusión.
class RoundsBreakdownList extends StatefulWidget {
  final List<RoundData> rounds;
  final bool collapsible;

  const RoundsBreakdownList({
    super.key,
    required this.rounds,
    this.collapsible = false,
  });

  /// Umbral visual: precisión "buena" por ronda (mismo criterio que la
  /// pantalla original).
  static const double _goodAccuracy = 0.7;
  static const double _badgeSize = 40;

  @override
  State<RoundsBreakdownList> createState() => _RoundsBreakdownListState();
}

class _RoundsBreakdownListState extends State<RoundsBreakdownList> {
  late bool _open = !widget.collapsible;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rounds = widget.rounds;
    final title = Text(
      widget.collapsible
          ? 'Detalle de las ${rounds.length} tareas'
          : 'Detalle de rondas',
      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
    );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!widget.collapsible)
            title
          else
            Semantics(
              button: true,
              expanded: _open,
              child: InkWell(
                borderRadius: AppRadius.mdAll,
                onTap: () => setState(() => _open = !_open),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: Row(
                    children: [
                      Expanded(child: title),
                      Text(
                        _open ? 'Ocultar' : 'Ver',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Icon(
                        _open
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                        color: AppColors.primary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (_open) ...[
            const SizedBox(height: AppSpacing.lg),
            for (var i = 0; i < rounds.length; i++) ...[
              if (i > 0) const SizedBox(height: AppSpacing.md),
              _RoundRow(round: rounds[i]),
            ],
          ],
        ],
      ),
    );
  }
}

class _RoundRow extends StatelessWidget {
  final RoundData round;

  const _RoundRow({required this.round});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final accuracyColor = round.accuracy >= RoundsBreakdownList._goodAccuracy
        ? AppColors.success
        : AppColors.warning;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.surfaceAlt,
        borderRadius: AppRadius.mdAll,
      ),
      child: Row(
        children: [
          Container(
            width: RoundsBreakdownList._badgeSize,
            height: RoundsBreakdownList._badgeSize,
            decoration: const BoxDecoration(
              color: AppColors.primary,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              '${round.roundNumber}',
              style: theme.textTheme.titleSmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Toques: ${round.clicks}  ·  Aciertos: ${round.hits}  ·  Fallos: ${round.misses}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                AnimatedProgressBar(
                  value: round.accuracy,
                  color: accuracyColor,
                  height: 8,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Text(
            '${(round.accuracy * 100).toStringAsFixed(0)}%',
            style: theme.textTheme.titleSmall?.copyWith(
              color: accuracyColor,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
