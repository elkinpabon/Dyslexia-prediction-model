import 'package:flutter/material.dart';

import '../../../data/models/round_data.dart';

/// Permite reutilizar los juegos sin que conozcan el acceso por código.
class AssignedActivityScope extends InheritedWidget {
  final List<RoundData> rounds;
  final int elapsedSeconds;
  final void Function(List<RoundData>, int) onProgress;
  final ValueChanged<ActivityRoundResult> onFinish;

  const AssignedActivityScope({
    super.key,
    required this.rounds,
    required this.elapsedSeconds,
    required this.onProgress,
    required this.onFinish,
    required super.child,
  });

  static AssignedActivityScope? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AssignedActivityScope>();

  @override
  bool updateShouldNotify(AssignedActivityScope oldWidget) => false;
}
