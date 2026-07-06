import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/child_profile.dart';
import '../../../shared/widgets/widgets.dart';

/// Colores cíclicos para los avatares de los niños.
const List<Color> _avatarColors = [
  AppColors.activityVisual,
  AppColors.activitySoundLetter,
  AppColors.activityMemory,
  AppColors.activityDictation,
  AppColors.activitySpelling,
];

/// Abre el diálogo de selección de niño. Devuelve el perfil elegido
/// o null si se cancela.
Future<ChildProfile?> showChildSelectorDialog(
  BuildContext context, {
  required List<ChildProfile> children,
  String? selectedChildId,
}) {
  return showAppDialog<ChildProfile>(
    context: context,
    builder: (context) => AppDialog(
      icon: Icons.face_rounded,
      iconColor: AppColors.secondary,
      title: '¿Quién va a jugar?',
      message: 'Elige el perfil del niño. Sus resultados se guardarán ahí.',
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 320),
        child: ListView.builder(
          shrinkWrap: true,
          itemCount: children.length,
          itemBuilder: (context, index) => Padding(
            padding: EdgeInsets.only(
              bottom: index == children.length - 1 ? 0 : AppSpacing.sm,
            ),
            child: _ChildOptionTile(
              child: children[index],
              accent: _avatarColors[index % _avatarColors.length],
              isSelected: children[index].id == selectedChildId,
              onTap: () => Navigator.pop(context, children[index]),
            ),
          ),
        ),
      ),
      actions: [
        AppButton.ghost(
          label: 'Cancelar',
          onPressed: () => Navigator.pop(context),
        ),
      ],
    ),
  );
}

/// Fila de un niño en el diálogo: avatar por inicial, nombre, edad y
/// check en el seleccionado.
class _ChildOptionTile extends StatelessWidget {
  final ChildProfile child;
  final Color accent;
  final bool isSelected;
  final VoidCallback onTap;

  const _ChildOptionTile({
    required this.child,
    required this.accent,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;

    return TapScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: isSelected
              ? accent.withValues(alpha: 0.1)
              : colors.surfaceAlt,
          borderRadius: AppRadius.mdAll,
          border: Border.all(
            color: isSelected ? accent.withValues(alpha: 0.5) : colors.border,
            width: isSelected ? 1.6 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text(
                child.name.isNotEmpty ? child.name[0].toUpperCase() : '?',
                style: theme.textTheme.titleLarge?.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    child.name,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '${child.age} años',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              Icon(Icons.check_circle_rounded, color: accent, size: 24),
          ],
        ),
      ),
    );
  }
}
