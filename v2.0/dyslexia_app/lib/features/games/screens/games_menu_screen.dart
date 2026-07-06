import 'package:flutter/material.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../../activities/dictation/text_rounds_screen.dart';
import '../../activities/memory/memory_rounds_screen.dart';
import '../../activities/sound_letter/sequence_rounds_screen.dart';
import '../../activities/spelling/speed_rounds_screen.dart';
import '../../activities/visual_discrimination/visual_discrimination_screen.dart';
import '../widgets/activity_card.dart';

/// Menú de juegos educativos: 5 actividades de práctica.
///
/// Los juegos NO generan predicción de dislexia; son solo entrenamiento.
class GamesMenuScreen extends StatelessWidget {
  final String userId;
  final String childId;

  const GamesMenuScreen({
    super.key,
    required this.userId,
    required this.childId,
  });

  /// Catálogo de actividades con su identidad visual y su pantalla.
  List<_ActivityDefinition> get _activities => [
        _ActivityDefinition(
          title: 'Discriminación Visual',
          subtitle: 'Letras confundibles',
          description: '10 rondas • Identifica diferencias entre b/d/p/q',
          icon: Icons.visibility_rounded,
          color: AppColors.activityVisual,
          screenBuilder: () => VisualDiscriminationActivityScreen(
            userId: userId,
            childId: childId,
          ),
        ),
        _ActivityDefinition(
          title: 'Sonido-Letra',
          subtitle: 'Correspondencia auditiva',
          description: '10 rondas • Escucha y selecciona la letra correcta',
          icon: Icons.hearing_rounded,
          color: AppColors.activitySoundLetter,
          screenBuilder: () => SequenceRoundsActivityScreen(
            userId: userId,
            childId: childId,
          ),
        ),
        _ActivityDefinition(
          title: 'Memoria Secuencial',
          subtitle: 'Secuencias de letras',
          description: '10 rondas • Memoriza y reproduce el orden',
          icon: Icons.memory_rounded,
          color: AppColors.activityMemory,
          screenBuilder: () => MemoryRoundsActivityScreen(
            userId: userId,
            childId: childId,
          ),
        ),
        _ActivityDefinition(
          title: 'Dictado Auditivo',
          subtitle: 'Escucha y escribe',
          description: '10 rondas • Transcribe las palabras correctamente',
          icon: Icons.keyboard_rounded,
          color: AppColors.activityDictation,
          screenBuilder: () => TextRoundsActivityScreen(
            userId: userId,
            childId: childId,
          ),
        ),
        _ActivityDefinition(
          title: 'Errores Ortográficos',
          subtitle: 'Detección de errores',
          description: '10 rondas • Encuentra palabras mal escritas',
          icon: Icons.spellcheck_rounded,
          color: AppColors.activitySpelling,
          screenBuilder: () => SpeedRoundsActivityScreen(
            userId: userId,
            childId: childId,
          ),
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final activities = _activities;
    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;

    return AppScaffold(
      accent: AppColors.info,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ScreenHeader(
            title: 'Juegos Educativos',
            subtitle: '5 actividades para practicar jugando',
            accent: AppColors.info,
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: AppSpacing.xxl),
            child: FadeSlideIn(
              child: StatusBanner(
                type: StatusBannerType.info,
                message:
                    'Elige una actividad para practicar. Los juegos NO generan '
                    'predicción de dislexia.',
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xxl,
                AppSpacing.xs,
                AppSpacing.xxl,
                AppSpacing.xxl,
              ),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: isLandscape ? 2 : 1,
                mainAxisSpacing: AppSpacing.lg,
                crossAxisSpacing: AppSpacing.lg,
                childAspectRatio: isLandscape ? 3.1 : 2.8,
              ),
              itemCount: activities.length,
              itemBuilder: (context, index) {
                final activity = activities[index];
                return FadeSlideIn.staggered(
                  index: index,
                  child: ActivityCard(
                    title: activity.title,
                    subtitle: activity.subtitle,
                    description: activity.description,
                    icon: activity.icon,
                    color: activity.color,
                    onTap: () =>
                        context.pushScreen(activity.screenBuilder()),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Definición de una actividad del menú (datos + constructor de pantalla).
class _ActivityDefinition {
  final String title;
  final String subtitle;
  final String description;
  final IconData icon;
  final Color color;
  final Widget Function() screenBuilder;

  const _ActivityDefinition({
    required this.title,
    required this.subtitle,
    required this.description,
    required this.icon,
    required this.color,
    required this.screenBuilder,
  });
}
