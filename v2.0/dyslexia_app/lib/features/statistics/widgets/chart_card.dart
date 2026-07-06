import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';

/// Contenedor estándar de gráfica: título de sección + [AppCard] de altura
/// fija + entrada animada barata ([FadeSlideIn] solo al montar; fl_chart ya
/// anima internamente los cambios de datos).
class ChartCard extends StatelessWidget {
  final String title;
  final double height;
  final Widget child;

  const ChartCard({
    super.key,
    required this.title,
    required this.child,
    this.height = 300,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return FadeSlideIn(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: SizedBox(height: height, child: child),
          ),
        ],
      ),
    );
  }
}
