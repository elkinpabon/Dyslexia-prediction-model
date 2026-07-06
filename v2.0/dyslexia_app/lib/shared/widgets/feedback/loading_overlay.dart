import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Overlay de carga bloqueante con blur y aparición animada.
///
/// API compatible con el LoadingOverlay original: `isLoading`, `message`,
/// `child`. El blur solo se aplica mientras está visible.
class LoadingOverlay extends StatelessWidget {
  final bool isLoading;
  final String? message;
  final Widget child;

  const LoadingOverlay({
    super.key,
    required this.isLoading,
    this.message,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        // IgnorePointer permite animar la salida sin bloquear toques.
        IgnorePointer(
          ignoring: !isLoading,
          child: AnimatedOpacity(
            duration: AppMotion.base,
            curve: AppMotion.standard,
            opacity: isLoading ? 1 : 0,
            child: isLoading
                ? BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.45),
                      alignment: Alignment.center,
                      child: _LoadingCard(message: message),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }
}

class _LoadingCard extends StatelessWidget {
  final String? message;

  const _LoadingCard({this.message});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xxxl),
      constraints: const BoxConstraints(maxWidth: 320),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.xlAll,
        boxShadow: AppShadows.medium(Colors.black),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 44,
            height: 44,
            child: CircularProgressIndicator(strokeWidth: 3.4),
          ),
          if (message != null) ...[
            const SizedBox(height: AppSpacing.xl),
            Text(
              message!,
              style: Theme.of(context).textTheme.titleSmall,
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }
}
