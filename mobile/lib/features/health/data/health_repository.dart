import 'package:dio/dio.dart';
import 'package:drift/drift.dart';

import '../../../core/api/generated/models/reading_insights_out.dart';
import '../../../core/api/manual/sync_models.dart';
import '../../../core/db/app_database.dart' as db;
import '../../../core/network/app_failure.dart';
import '../../../core/sync/outbox_store.dart';
import '../../../core/sync/sync_engine.dart';
import '../../plan/domain/plan_dates.dart';
import '../domain/reading.dart';

/// `GET /health-readings/insights`. Readings themselves go through the
/// outbox and come back with the change feed.
class HealthApi {
  HealthApi(this._dio);

  final Dio _dio;

  Future<ReadingInsights> insights({int days = 30}) async {
    try {
      final response = await _dio.get<Object>(
        '/api/v1/health-readings/insights',
        queryParameters: <String, Object?>{'days': days},
      );
      final data = response.data;
      if (data is! Map) {
        throw const HealthException('UNEXPECTED');
      }
      final out = ReadingInsightsOut.fromJson(Map<String, Object?>.from(data));
      final pressure = out.bloodPressure;
      return ReadingInsights(
        days: out.days,
        bloodPressure: pressure == null
            ? null
            : SodiumPressure(
                sodiumLimitMg: pressure.sodiumLimitMg.toDouble(),
                overMean: pressure.overLimit.mean.toDouble(),
                overN: pressure.overLimit.n,
                withinMean: pressure.withinLimit.mean.toDouble(),
                withinN: pressure.withinLimit.n,
              ),
        glucose: out.glucose == null
            ? null
            : <CarbBand>[
                for (final band in out.glucose!)
                  CarbBand(
                    carbMinG: band.carbMinG.toDouble(),
                    carbMaxG: band.carbMaxG.toDouble(),
                    meanGlucose: band.meanGlucoseMgdl.toDouble(),
                    n: band.n,
                  ),
              ],
      );
    } on DioException catch (error) {
      throw switch (mapDioException(error)) {
        NetworkUnavailable() ||
        Timeout() => const HealthException('NETWORK', network: true),
        ApiProblem(:final status, :final code) =>
          status >= 500
              ? const HealthException('NETWORK', network: true)
              : HealthException(code),
        UnexpectedResponse() => const HealthException('UNEXPECTED'),
      };
    }
  }
}

/// The outbox key of one reading.
String readingRef(String clientUuid) => 'reading:$clientUuid';

/// Readings are written on the phone first and sent with the outbox, like
/// weights and water.
class HealthRepository {
  HealthRepository(
    this._database,
    this._outbox,
    this._api, {
    DateTime Function()? now,
    this._onAction,
  }) : _now = now ?? DateTime.now;

  final db.AppDatabase _database;
  final OutboxStore _outbox;
  final HealthApi _api;
  final DateTime Function() _now;
  final void Function()? _onAction;

  Future<String> add(ReadingDraft draft) async {
    _validate(draft);
    final clientUuid = _outbox.newId();
    final updatedAt = _now().toUtc();
    await _database.transaction(() async {
      await _write(clientUuid, draft, updatedAt);
      await _outbox.enqueue(
        ReadingCreateOp(
          opId: _outbox.newId(),
          clientUuid: clientUuid,
          values: _values(draft, updatedAt),
        ),
        clientUuid: clientUuid,
        entityRef: readingRef(clientUuid),
      );
    });
    _onAction?.call();
    return clientUuid;
  }

  /// A reading the server never stored is created again with the new
  /// values; otherwise the full values replace the stored ones.
  Future<void> edit(String clientUuid, ReadingDraft draft) async {
    _validate(draft);
    final updatedAt = _now().toUtc();
    await _database.transaction(() async {
      final ops = await _outbox.forEntity(readingRef(clientUuid));
      final unsent = ops.any((QueuedOp op) => op.opType == 'READING_CREATE');
      await _outbox.remove(<String>[for (final op in ops) op.opId]);
      await _write(clientUuid, draft, updatedAt);
      final values = _values(draft, updatedAt);
      await _outbox.enqueue(
        unsent
            ? ReadingCreateOp(
                opId: _outbox.newId(),
                clientUuid: clientUuid,
                values: values,
              )
            : ReadingUpdateOp(
                opId: _outbox.newId(),
                clientUuid: clientUuid,
                values: values,
              ),
        clientUuid: clientUuid,
        entityRef: readingRef(clientUuid),
      );
    });
    _onAction?.call();
  }

  /// A reading not sent yet is simply dropped.
  Future<void> delete(String clientUuid) async {
    await _database.transaction(() async {
      final ops = await _outbox.forEntity(readingRef(clientUuid));
      final unsent = ops.any((QueuedOp op) => op.opType == 'READING_CREATE');
      await _outbox.remove(<String>[for (final op in ops) op.opId]);
      final row = _database.update(_database.healthReadings)
        ..where((t) => t.clientUuid.equals(clientUuid));
      if (unsent) {
        await (_database.delete(
          _database.healthReadings,
        )..where((t) => t.clientUuid.equals(clientUuid))).go();
        return;
      }
      await row.write(
        const db.HealthReadingsCompanion(state: Value(logDeleting)),
      );
      await _outbox.enqueue(
        ReadingDeleteOp(opId: _outbox.newId(), clientUuid: clientUuid),
        clientUuid: clientUuid,
        entityRef: readingRef(clientUuid),
      );
    });
    _onAction?.call();
  }

  /// Readings of [kind], newest first.
  Stream<List<HealthReading>> watch(ReadingKind kind) {
    final query = _database.select(_database.healthReadings)
      ..where(
        (t) => t.kind.equals(kind.wire) & t.state.equals(logDeleting).not(),
      )
      ..orderBy(<OrderClauseGenerator<db.$HealthReadingsTable>>[
        (t) => OrderingTerm.desc(t.measuredAt),
      ]);
    return query.watch().map(
      (List<db.HealthReading> rows) => <HealthReading>[
        for (final row in rows) _reading(row),
      ],
    );
  }

  /// The newest reading of any kind.
  Stream<HealthReading?> watchLatest() {
    final query = _database.select(_database.healthReadings)
      ..where((t) => t.state.equals(logDeleting).not())
      ..orderBy(<OrderClauseGenerator<db.$HealthReadingsTable>>[
        (t) => OrderingTerm.desc(t.measuredAt),
      ])
      ..limit(1);
    return query.watchSingleOrNull().map(
      (db.HealthReading? row) => row == null ? null : _reading(row),
    );
  }

  Future<ReadingInsights> insights({int days = 30}) =>
      _api.insights(days: days);

  /// One entry per local date from [from] to [to]: the mean reading and the
  /// day's sodium (blood pressure) or carbohydrate (glucose) from the cached
  /// adherence days.
  Future<List<ReadingDay>> chartDays(
    ReadingKind kind,
    DateTime from,
    DateTime to,
  ) async {
    final first = dateOnly(from);
    final last = dateOnly(to);
    final readings =
        await (_database.select(_database.healthReadings)..where(
              (t) =>
                  t.kind.equals(kind.wire) &
                  t.state.equals(logDeleting).not() &
                  t.measuredAt.isBiggerOrEqualValue(
                    first.subtract(const Duration(days: 1)).toUtc(),
                  ) &
                  t.measuredAt.isSmallerThanValue(
                    last.add(const Duration(days: 2)).toUtc(),
                  ),
            ))
            .get();
    final adherence =
        await (_database.select(_database.adherenceDays)..where(
              (t) => t.date.isBetweenValues(isoDate(first), isoDate(last)),
            ))
            .get();
    final intake = <String, double?>{
      for (final day in adherence)
        day.date: kind == ReadingKind.bloodPressure ? day.sodiumMg : day.carbG,
    };
    final byDay = <String, List<db.HealthReading>>{};
    for (final row in readings) {
      final key = isoDate(dateOnly(row.measuredAt.toLocal()));
      byDay.putIfAbsent(key, () => <db.HealthReading>[]).add(row);
    }
    final days = <ReadingDay>[];
    for (
      var date = first;
      !date.isAfter(last);
      date = DateTime(date.year, date.month, date.day + 1)
    ) {
      final key = isoDate(date);
      final rows = byDay[key] ?? const <db.HealthReading>[];
      double? mean(int? Function(db.HealthReading row) pick) {
        final values = <int>[
          for (final row in rows)
            if (pick(row) case final int value) value,
        ];
        if (values.isEmpty) {
          return null;
        }
        return values.reduce((int a, int b) => a + b) / values.length;
      }

      days.add(
        ReadingDay(
          date: date,
          high: kind == ReadingKind.bloodPressure
              ? mean((db.HealthReading row) => row.systolic)
              : mean((db.HealthReading row) => row.glucoseMgdl),
          low: kind == ReadingKind.bloodPressure
              ? mean((db.HealthReading row) => row.diastolic)
              : null,
          intake: intake[key],
        ),
      );
    }
    return days;
  }

  void _validate(ReadingDraft draft) {
    final problem = draft.problem(_now());
    if (problem != null) {
      throw HealthException(problem);
    }
  }

  Future<void> _write(
    String clientUuid,
    ReadingDraft draft,
    DateTime updatedAt,
  ) async {
    final verdict = draft.classify();
    await _database
        .into(_database.healthReadings)
        .insertOnConflictUpdate(
          db.HealthReadingsCompanion.insert(
            clientUuid: clientUuid,
            kind: draft.kind.wire,
            systolic: Value(draft.systolic),
            diastolic: Value(draft.diastolic),
            pulse: Value(draft.pulse),
            glucoseMgdl: Value(draft.glucoseMgdl),
            glucoseContext: Value(draft.glucoseContext?.wire),
            note: Value(draft.note),
            measuredAt: draft.measuredAt.toUtc(),
            updatedAt: updatedAt,
            category: verdict.category.wire,
            urgent: verdict.urgent,
            state: logPending,
            source: Value(draft.source),
            externalId: Value(draft.externalId),
            deviceName: Value(draft.deviceName),
          ),
        );
  }

  ReadingValues _values(ReadingDraft draft, DateTime updatedAt) {
    return ReadingValues(
      kind: draft.kind.wire,
      measuredAt: draft.measuredAt,
      updatedAt: updatedAt,
      systolic: draft.systolic,
      diastolic: draft.diastolic,
      pulse: draft.pulse,
      glucoseMgdl: draft.glucoseMgdl,
      glucoseContext: draft.glucoseContext?.wire,
      note: draft.note,
      source: draft.source,
      externalId: draft.externalId,
      deviceName: draft.deviceName,
    );
  }

  HealthReading _reading(db.HealthReading row) {
    return HealthReading(
      clientUuid: row.clientUuid,
      kind: ReadingKind.fromWire(row.kind),
      measuredAt: row.measuredAt.toLocal(),
      category: ReadingCategory.fromWire(row.category),
      urgent: row.urgent,
      pending: row.state == logPending,
      rejected: row.state == logRejected,
      systolic: row.systolic,
      diastolic: row.diastolic,
      pulse: row.pulse,
      glucoseMgdl: row.glucoseMgdl,
      glucoseContext: GlucoseContext.fromWire(row.glucoseContext),
      note: row.note,
      source: row.source,
      deviceName: row.deviceName,
    );
  }
}
