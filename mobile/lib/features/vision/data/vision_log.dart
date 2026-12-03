import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/manual/sync_models.dart';
import '../../../core/db/app_database.dart' as db;
import '../../../core/db/database_provider.dart';
import '../../../core/sync/outbox_store.dart';
import '../../../core/sync/sync_engine.dart';
import '../../logging/data/logging_providers.dart';
import '../../plan/data/plan_providers.dart';
import '../../plan/domain/plan_dates.dart';
import '../domain/plate.dart';

final visionLogProvider = Provider<VisionLog>((ref) {
  return VisionLog(
    ref.watch(appDatabaseProvider),
    ref.watch(outboxStoreProvider),
    now: ref.watch(planClockProvider),
  );
});

/// Writes a photographed plate as a DISH in the outbox.
class VisionLog {
  VisionLog(this._database, this._outbox, {required this._now});

  final db.AppDatabase _database;
  final OutboxStore _outbox;
  final DateTime Function() _now;

  Future<void> logDish({
    required String label,
    required String slot,
    required List<PlateItem> items,
    required double kcal,
    required double protein,
    required double carbs,
    required double fat,
  }) async {
    final matched = <PlateItem>[
      for (final item in items)
        if (item.ingredientId != null) item,
    ];
    if (matched.isEmpty) {
      throw const VisionLogException();
    }
    final at = _now();
    await _database.transaction(() async {
      final clientUuid = _outbox.newId();
      await _database
          .into(_database.consumptionLogs)
          .insert(
            db.ConsumptionLogsCompanion.insert(
              clientUuid: clientUuid,
              kind: 'DISH',
              logDate: isoDate(dateOnly(at)),
              slot: Value(slot),
              consumedAt: at.toUtc(),
              name: Value(label),
              kcal: Value(kcal),
              proteinG: Value(protein),
              carbG: Value(carbs),
              fatG: Value(fat),
              state: logPending,
            ),
          );
      await _outbox.enqueue(
        DishLogCreateOp(
          opId: _outbox.newId(),
          clientUuid: clientUuid,
          label: label,
          items: <DishPart>[
            for (final item in matched)
              DishPart(
                label: item.ingredientLabel ?? item.name,
                grams: item.grams,
                ingredientId: item.ingredientId,
              ),
          ],
          consumedAt: at,
          slot: slot,
        ),
        clientUuid: clientUuid,
        entityRef: consumptionRef(clientUuid),
      );
    });
  }
}

class VisionLogException implements Exception {
  const VisionLogException();
}
