import 'package:drift/drift.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../../core/db/app_database.dart' as db;
import '../../../core/db/database_provider.dart';
import '../../../core/sync/sync_engine.dart';
import '../../health/domain/reading.dart';
import '../../plan/data/plan_providers.dart';
import '../../plan/data/user_context.dart';
import '../../plan/domain/plan_dates.dart';
import '../domain/report.dart';

/// Reads the report period from the phone's tables. Nothing goes online.
class ReportSource {
  ReportSource(this._database);

  final db.AppDatabase _database;

  Future<ReportInputs> load({
    required DateTime from,
    required DateTime to,
    required ReportProfile profile,
  }) async {
    final first = isoDate(from);
    final last = isoDate(to);
    final weights =
        await (_database.select(_database.weights)
              ..where((t) => t.measuredOn.isBetweenValues(first, last))
              ..orderBy([(t) => OrderingTerm(expression: t.measuredOn)]))
            .get();
    final readings =
        await (_database.select(_database.healthReadings)..where(
              (t) =>
                  t.state.equals(logDeleting).not() &
                  t.measuredAt.isBetweenValues(
                    from,
                    to.add(const Duration(days: 1)),
                  ),
            ))
            .get();
    final days = await (_database.select(
      _database.adherenceDays,
    )..where((t) => t.date.isBetweenValues(first, last))).get();
    final logs =
        await (_database.select(_database.consumptionLogs)..where(
              (t) =>
                  t.logDate.isBetweenValues(first, last) &
                  t.state.equals(logConfirmed),
            ))
            .get();
    return ReportInputs(
      from: from,
      to: to,
      profile: profile,
      weights: <ReportWeight>[
        for (final row in weights)
          ReportWeight(DateTime.parse(row.measuredOn), row.weightKg),
      ],
      readings: <ReportReading>[
        for (final row in readings)
          ReportReading(
            kind: ReadingKind.fromWire(row.kind),
            category: ReadingCategory.fromWire(row.category),
            measuredAt: row.measuredAt.toLocal(),
            systolic: row.systolic,
            diastolic: row.diastolic,
            glucoseMgdl: row.glucoseMgdl,
            glucoseContext: row.glucoseContext == null
                ? null
                : GlucoseContext.fromWire(row.glucoseContext!),
          ),
      ],
      days: <ReportDay>[
        for (final row in days)
          ReportDay(
            day: DateTime.parse(row.date),
            logCount: row.logCount,
            status: row.status,
            kcal: row.kcal,
            targetKcal: row.targetKcal,
            sodiumMg: row.sodiumMg,
            sugarsG: row.sugarsG,
            saturatedFatG: row.saturatedFatG,
            fiberG: row.fiberG,
          ),
      ],
      mealNames: <String>[
        for (final row in logs)
          if (row.name case final String name when name.trim().isNotEmpty)
            name.trim(),
      ],
    );
  }
}

final reportSourceProvider = Provider<ReportSource>((ref) {
  return ReportSource(ref.watch(appDatabaseProvider));
});

/// The report inputs for the last [days] days ending today.
final reportInputsProvider = FutureProvider.autoDispose
    .family<ReportInputs, int>((ref, int days) async {
      final today = dateOnly(ref.watch(planClockProvider)());
      final user = ref.watch(userContextProvider);
      final names = await ref
          .watch(conditionNamesProvider.future)
          .catchError((Object _) => const <String, String>{});
      final profile = ReportProfile(
        goalType: user?.goalType ?? 'MAINTAIN',
        conditions: <String>[
          for (final code in user?.conditions ?? const <String>[])
            names[code] ?? code,
        ],
        sex: user?.sex,
        heightCm: user?.heightCm,
        targetKcal: user?.target?.kcal,
      );
      return ref
          .watch(reportSourceProvider)
          .load(
            from: today.subtract(Duration(days: days - 1)),
            to: today,
            profile: profile,
          );
    });

/// The app's own Arabic font (IBM Plex Sans Arabic, SIL OFL 1.1), embedded
/// in the PDF so Arabic renders on any viewer.
final reportFontsProvider = FutureProvider<(ByteData, ByteData)>((ref) async {
  final regular = await rootBundle.load(
    'assets/fonts/IBMPlexSansArabic-Regular.ttf',
  );
  final bold = await rootBundle.load('assets/fonts/IBMPlexSansArabic-Bold.ttf');
  return (regular, bold);
});

/// Opens the system share sheet (WhatsApp, e-mail, files). The app uploads
/// nothing itself.
final reportShareProvider =
    Provider<Future<void> Function(Uint8List bytes, String filename)>((ref) {
      return (Uint8List bytes, String filename) async {
        await Printing.sharePdf(bytes: bytes, filename: filename);
      };
    });
