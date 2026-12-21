import 'dart:convert';

import 'package:dyslexia_app/data/models/round_data.dart';
import 'package:dyslexia_app/data/models/screening_progress.dart';
import 'package:dyslexia_app/data/services/db/screening_progress_service.dart';
import 'package:dyslexia_app/data/services/db/storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Conserva avances distintos y elimina solo los perfiles indicados',
    () async {
      ScreeningProgress progress(String owner, String child) =>
          ScreeningProgress(
            userId: owner,
            childId: child,
            nextTask: 1,
            rounds: [
              RoundData.calculate(
                roundNumber: 1,
                clicks: 1,
                hits: 1,
                misses: 0,
              ),
            ],
            elapsedSeconds: 10,
            savedAt: DateTime.now(),
          );

      SharedPreferences.setMockInitialValues({
        'screening_progress': jsonEncode(progress('a', 'anterior').toJson()),
      });
      await StorageService().initialize();
      final service = ScreeningProgressService();
      await service.save(progress('a', 'uno'));
      await service.save(progress('a', 'dos'));
      await service.save(progress('b', 'uno'));
      await service.save(
        ScreeningProgress(
          userId: 'a',
          childId: 'recién iniciado',
          nextTask: 0,
          rounds: const [],
          elapsedSeconds: 0,
          savedAt: DateTime.now(),
        ),
      );
      expect(
        (await service.loadFor(
          userId: 'a',
          childId: 'recién iniciado',
        ))?.nextTask,
        0,
      );

      expect(
        await service.loadFor(userId: 'a', childId: 'anterior'),
        isNotNull,
      );
      await service.clearFor(userId: 'a', childId: 'uno');
      expect(await service.loadFor(userId: 'a', childId: 'uno'), isNull);
      expect(await service.loadFor(userId: 'a', childId: 'dos'), isNotNull);
      await service.clearFor(userId: 'a');
      expect(await service.loadFor(userId: 'a', childId: 'anterior'), isNull);
      expect(await service.loadFor(userId: 'a', childId: 'dos'), isNull);
      expect(await service.loadFor(userId: 'b', childId: 'uno'), isNotNull);
    },
  );
}
