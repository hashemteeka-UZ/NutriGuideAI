import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database_provider.dart';
import '../../../core/network/dio_provider.dart';
import '../../logging/data/logging_providers.dart';
import '../../plan/data/plan_providers.dart';
import '../../plan/data/user_context.dart';
import '../domain/reading.dart';
import 'health_repository.dart';

final healthApiProvider = Provider<HealthApi>((ref) {
  return HealthApi(ref.watch(dioProvider));
});

final healthRepositoryProvider = Provider<HealthRepository>((ref) {
  return HealthRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(outboxStoreProvider),
    ref.watch(healthApiProvider),
    now: ref.watch(planClockProvider),
    onAction: () => ref.read(syncTriggerProvider).soon(),
  );
});

final readingsProvider =
    StreamProvider.family<List<HealthReading>, ReadingKind>((
      ref,
      ReadingKind kind,
    ) {
      return ref.watch(healthRepositoryProvider).watch(kind);
    });

final latestReadingProvider = StreamProvider<HealthReading?>((ref) {
  return ref.watch(healthRepositoryProvider).watchLatest();
});

final readingInsightsProvider = FutureProvider<ReadingInsights>((ref) {
  return ref.watch(healthRepositoryProvider).insights();
});

/// Conditions that make the readings card worth showing on Today.
const readingConditions = <String>{
  'HYPERTENSION',
  'DIABETES_T2',
  'DIABETES_INSULIN',
  'HEART_DISEASE',
};

/// True when Today shows «آخر قراءة»: the user has a matching condition or
/// has logged any reading.
final showReadingsCardProvider = Provider<bool>((ref) {
  final conditions =
      ref.watch(userContextProvider)?.conditions ?? const <String>[];
  if (conditions.any(readingConditions.contains)) {
    return true;
  }
  return ref.watch(latestReadingProvider).asData?.value != null;
});
