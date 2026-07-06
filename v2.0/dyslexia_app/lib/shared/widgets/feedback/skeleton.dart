import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Bloque skeleton con shimmer sutil para estados de carga de contenido.
///
/// Un único [AnimationController] por instancia; para listas usa
/// [SkeletonList] que comparte el mismo shimmer entre todas las filas.
class Skeleton extends StatefulWidget {
  final double? width;
  final double height;
  final BorderRadius? borderRadius;
  final bool circle;

  const Skeleton({
    super.key,
    this.width,
    this.height = 16,
    this.borderRadius,
    this.circle = false,
  });

  const Skeleton.circle({super.key, double size = 48})
      : width = size,
        height = size,
        borderRadius = null,
        circle = true;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = context.colors.surfaceAlt;
    final highlight = context.colors.border;
    return FadeTransition(
      // Anima solo la opacidad de un contenedor estático: barato.
      opacity: Tween<double>(begin: 0.55, end: 1).animate(
        CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
      ),
      child: Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: Color.lerp(base, highlight, 0.5),
          shape: widget.circle ? BoxShape.circle : BoxShape.rectangle,
          borderRadius:
              widget.circle ? null : (widget.borderRadius ?? AppRadius.smAll),
        ),
      ),
    );
  }
}

/// Skeleton de una card de lista (avatar + dos líneas).
class SkeletonCard extends StatelessWidget {
  const SkeletonCard({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: AppSpacing.card,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: colors.border),
      ),
      child: const Row(
        children: [
          Skeleton.circle(size: 52),
          SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Skeleton(width: 160, height: 18),
                SizedBox(height: AppSpacing.sm),
                Skeleton(width: 100, height: 14),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Lista de skeletons para pantallas que cargan colecciones.
class SkeletonList extends StatelessWidget {
  final int itemCount;

  const SkeletonList({super.key, this.itemCount = 4});

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: AppSpacing.screen,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: itemCount,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.lg),
      itemBuilder: (_, __) => const SkeletonCard(),
    );
  }
}
