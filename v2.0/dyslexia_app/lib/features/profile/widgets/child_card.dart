import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/child_profile.dart';
import '../../../shared/widgets/widgets.dart';

/// Paleta fija para avatares de niños; el color se deriva del nombre para
/// que cada niño conserve siempre el mismo color.
const List<Color> _avatarPalette = [
  AppColors.activityVisual,
  AppColors.activitySoundLetter,
  AppColors.activityMemory,
  AppColors.activityDictation,
  AppColors.activitySpelling,
  AppColors.secondary,
  AppColors.accent,
  AppColors.primary,
];

/// Color de avatar determinista derivado del nombre del niño.
Color avatarColorForName(String name) {
  var hash = 0;
  for (final unit in name.trim().toLowerCase().codeUnits) {
    hash = (hash + unit) % _avatarPalette.length;
  }
  return _avatarPalette[hash];
}

/// Avatar circular con la inicial del niño.
class ChildAvatar extends StatelessWidget {
  final String name;
  final double size;

  const ChildAvatar({super.key, required this.name, this.size = 56});

  @override
  Widget build(BuildContext context) {
    final color = avatarColorForName(name);
    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        shape: BoxShape.circle,
        border: Border.all(color: color.withValues(alpha: 0.4), width: 1.6),
      ),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: TextStyle(
          color: color,
          fontSize: size * 0.42,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// Card de un perfil de niño: avatar con inicial, datos, estado seleccionado
/// y acciones (ver resultados, editar, eliminar).
class ChildCard extends StatelessWidget {
  final ChildProfile child;
  final bool isSelected;
  final VoidCallback onSelect;
  final VoidCallback onViewResults;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const ChildCard({
    super.key,
    required this.child,
    required this.isSelected,
    required this.onSelect,
    required this.onViewResults,
    required this.onEdit,
    required this.onDelete,
  });

  String _formatDate(DateTime date) => '${date.day}/${date.month}/${date.year}';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final accent = avatarColorForName(child.name);

    return AppCard(
      onTap: onSelect,
      color: isSelected
          ? Color.alphaBlend(
              AppColors.success.withValues(alpha: 0.06),
              colors.surface,
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ChildAvatar(name: child.name),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      child.name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Edad: ${child.age} años',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                    if (child.dateOfBirth != null)
                      Text(
                        'Nacimiento: ${_formatDate(child.dateOfBirth!)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              AnimatedSwitcher(
                duration: AppMotion.fast,
                child: isSelected
                    ? const Icon(
                        Icons.check_circle_rounded,
                        key: ValueKey('selected'),
                        color: AppColors.success,
                        size: 28,
                      )
                    : const SizedBox(key: ValueKey('unselected'), width: 28),
              ),
            ],
          ),
          if (child.notes != null && child.notes!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              'Notas: ${child.notes}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.textSecondary,
                fontStyle: FontStyle.italic,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Ver resultados',
                  icon: Icons.bar_chart_rounded,
                  color: accent,
                  expanded: true,
                  onPressed: onViewResults,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              _CardIconAction(
                icon: Icons.edit_rounded,
                color: AppColors.info,
                tooltip: 'Editar perfil',
                onTap: onEdit,
              ),
              const SizedBox(width: AppSpacing.sm),
              _CardIconAction(
                icon: Icons.delete_rounded,
                color: AppColors.error,
                tooltip: 'Eliminar perfil',
                onTap: onDelete,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Botón cuadrado de icono para acciones secundarias de la card.
class _CardIconAction extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onTap;

  const _CardIconAction({
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: TapScale(
        onTap: onTap,
        child: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: AppRadius.mdAll,
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Icon(icon, color: color, size: 24),
        ),
      ),
    );
  }
}
