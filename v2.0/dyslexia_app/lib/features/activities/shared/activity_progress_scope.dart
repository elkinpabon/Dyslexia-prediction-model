import 'package:flutter/material.dart';

import '../../../data/models/round_data.dart';

/// Avance compartido por el juego libre y el acceso por código.
class ActivityProgressScope extends InheritedWidget {
  final String attemptId;
  final List<RoundData> rounds;
  final int elapsedSeconds;
  final bool isResuming;
  final VoidCallback? onStart;
  final void Function(List<RoundData>, int) onProgress;
  final ValueChanged<ActivityRoundResult> onFinish;

  const ActivityProgressScope({
    super.key,
    required this.attemptId,
    required this.rounds,
    required this.elapsedSeconds,
    this.isResuming = false,
    this.onStart,
    required this.onProgress,
    required this.onFinish,
    required super.child,
  });

  static ActivityProgressScope? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ActivityProgressScope>();

  @override
  bool updateShouldNotify(ActivityProgressScope oldWidget) => false;
}
