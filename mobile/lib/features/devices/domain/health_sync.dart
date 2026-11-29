/// Health Connect records, mapped into the app's own readings, weights and
/// daily totals. The plugin stays behind [HealthGateway]; these types are
/// what the rest of the app sees.
library;

import '../../health/domain/reading.dart';
import '../../plan/domain/plan_dates.dart';

/// mmol/L to mg/dL (ADA / IFCC factor).
const mmolToMgdl = 18.016;

enum HcKind { bloodPressure, glucose, weight, steps, sleep, restingHeartRate }

enum HcAvailability { available, missing, unavailable }

/// One change read from Health Connect. Glucose may arrive in mmol/L.
class HcRecord {
  const HcRecord({
    required this.id,
    required this.kind,
    required this.time,
    this.deviceName,
    this.systolic,
    this.diastolic,
    this.heartRate,
    this.glucose,
    this.glucoseUnit = 'mg/dL',
    this.mealRelation,
    this.weightKg,
    this.steps,
    this.sleepMinutes,
    this.restingHr,
  });

  final String id;
  final HcKind kind;
  final DateTime time;
  final String? deviceName;
  final int? systolic;
  final int? diastolic;
  final int? heartRate;

  /// The value in [glucoseUnit].
  final double? glucose;
  final String glucoseUnit;

  /// FASTING, BEFORE_MEAL, AFTER_MEAL, or null.
  final String? mealRelation;
  final double? weightKg;
  final int? steps;
  final int? sleepMinutes;
  final int? restingHr;
}

/// mg/dL, rounded. mmol/L is multiplied by 18.016; anything else is refused.
int? glucoseMgdl(HcRecord record) {
  final value = record.glucose;
  if (value == null) {
    return null;
  }
  final unit = record.glucoseUnit.trim().toLowerCase();
  if (unit == 'mmol/l' || unit == 'mmol') {
    return (value * mmolToMgdl).round();
  }
  if (unit == 'mg/dl' || unit == 'mgdl') {
    return value.round();
  }
  return null;
}

/// Health Connect's relation-to-meal. Missing or unknown becomes RANDOM.
GlucoseContext glucoseContextOf(String? relation) {
  return switch (relation) {
    'FASTING' => GlucoseContext.fasting,
    'BEFORE_MEAL' => GlucoseContext.beforeMeal,
    'AFTER_MEAL' => GlucoseContext.afterMeal2h,
    _ => GlucoseContext.random,
  };
}

/// Drops records whose id was already stored. The first of a duplicate id wins.
List<HcRecord> dedupe(Iterable<HcRecord> records, Set<String> seen) {
  final fresh = <HcRecord>[];
  for (final record in records) {
    if (seen.add(record.id)) {
      fresh.add(record);
    }
  }
  return fresh;
}

/// One local day's steps, sleep and resting heart rate.
class DayActivity {
  const DayActivity({this.steps, this.sleepMinutes, this.restingHr});

  final int? steps;
  final int? sleepMinutes;
  final int? restingHr;

  DayActivity merge(HcRecord record) {
    return DayActivity(
      steps: record.steps == null ? steps : (steps ?? 0) + record.steps!,
      sleepMinutes: record.sleepMinutes == null
          ? sleepMinutes
          : (sleepMinutes ?? 0) + record.sleepMinutes!,
      restingHr: record.restingHr ?? restingHr,
    );
  }
}

/// Sums steps and sleep that fall on [localDay] in [zoneOffset], and keeps
/// the latest resting heart rate of that day.
Map<DateTime, DayActivity> dailyTotals(
  Iterable<HcRecord> records,
  Duration zoneOffset,
) {
  final days = <DateTime, DayActivity>{};
  for (final record in records) {
    if (record.kind != HcKind.steps &&
        record.kind != HcKind.sleep &&
        record.kind != HcKind.restingHeartRate) {
      continue;
    }
    final local = record.time.toUtc().add(zoneOffset);
    final day = DateTime.utc(local.year, local.month, local.day);
    days[day] = (days[day] ?? const DayActivity()).merge(record);
  }
  return days;
}

/// Whether a newly synced reading should raise the out-of-range notice.
/// At most one per kind per 6 hours, and never for a reading older than 24 h.
bool shouldAlert({
  required Classification classification,
  required DateTime measuredAt,
  required DateTime now,
  required DateTime? lastAlertAt,
}) {
  final notable =
      classification.urgent ||
      classification.category == ReadingCategory.bpStage2 ||
      classification.category == ReadingCategory.glucoseHigh;
  if (!notable) {
    return false;
  }
  if (now.difference(measuredAt) > const Duration(hours: 24)) {
    return false;
  }
  if (measuredAt.isAfter(now.add(const Duration(minutes: 5)))) {
    return false;
  }
  if (lastAlertAt != null &&
      now.difference(lastAlertAt) < const Duration(hours: 6)) {
    return false;
  }
  return true;
}

/// «7 س 10 د» from a minute count. Hours may be zero.
String sleepLabel(int minutes, {bool arabic = true}) {
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  if (!arabic) {
    if (hours == 0) {
      return '$rest min';
    }
    if (rest == 0) {
      return '$hours h';
    }
    return '$hours h $rest min';
  }
  if (hours == 0) {
    return '$rest د';
  }
  if (rest == 0) {
    return '$hours س';
  }
  return '$hours س $rest د';
}

/// Libyan emergency number. Phase D will make this configurable; the
/// notification action uses the same constant.
const ambulanceNumber = '193';

/// One weight sample ready for `WEIGHT_PUT`.
class PlannedWeight {
  const PlannedWeight({
    required this.day,
    required this.kg,
    required this.externalId,
    required this.updatedAt,
    this.deviceName,
  });

  final String day;
  final double kg;
  final String externalId;
  final DateTime updatedAt;
  final String? deviceName;
}

/// What a sync should write. Alerts are readings that passed [shouldAlert].
class PlannedSync {
  const PlannedSync({
    required this.readings,
    required this.weights,
    required this.days,
    required this.lastBpAlert,
    required this.lastGlucoseAlert,
    required this.sleepMinutes,
  });

  final List<({ReadingDraft draft, bool alert})> readings;
  final List<PlannedWeight> weights;
  final Map<DateTime, DayActivity> days;
  final DateTime? lastBpAlert;
  final DateTime? lastGlucoseAlert;

  /// Sleep that ended on the local day before [now].
  final int? sleepMinutes;
}

DateTime _localDay(DateTime time, Duration zoneOffset) {
  final local = time.toUtc().add(zoneOffset);
  return DateTime.utc(local.year, local.month, local.day);
}

/// Maps new Health Connect records into readings, weights and daily totals.
/// [seen] is updated with every id, including records the phone refuses.
PlannedSync planHealthSync({
  required List<HcRecord> records,
  required Set<String> seen,
  required DateTime now,
  required Duration zoneOffset,
  DateTime? lastBpAlert,
  DateTime? lastGlucoseAlert,
}) {
  final fresh = dedupe(records, seen);
  final readings = <({ReadingDraft draft, bool alert})>[];
  final weights = <PlannedWeight>[];
  for (final record in fresh) {
    switch (record.kind) {
      case HcKind.bloodPressure:
        final systolic = record.systolic;
        final diastolic = record.diastolic;
        if (systolic == null || diastolic == null) {
          continue;
        }
        final draft = ReadingDraft.bloodPressure(
          systolic: systolic,
          diastolic: diastolic,
          pulse: record.heartRate,
          measuredAt: record.time,
          source: 'HEALTH_CONNECT',
          externalId: record.id,
          deviceName: record.deviceName,
        );
        if (draft.problem(now) != null) {
          continue;
        }
        final verdict = draft.classify();
        final alert = shouldAlert(
          classification: verdict,
          measuredAt: record.time,
          now: now,
          lastAlertAt: lastBpAlert,
        );
        if (alert) {
          lastBpAlert = now;
        }
        readings.add((draft: draft, alert: alert));
      case HcKind.glucose:
        final mgdl = glucoseMgdl(record);
        if (mgdl == null) {
          continue;
        }
        final draft = ReadingDraft.glucose(
          glucoseMgdl: mgdl,
          glucoseContext: glucoseContextOf(record.mealRelation),
          measuredAt: record.time,
          source: 'HEALTH_CONNECT',
          externalId: record.id,
          deviceName: record.deviceName,
        );
        if (draft.problem(now) != null) {
          continue;
        }
        final verdict = draft.classify();
        final alert = shouldAlert(
          classification: verdict,
          measuredAt: record.time,
          now: now,
          lastAlertAt: lastGlucoseAlert,
        );
        if (alert) {
          lastGlucoseAlert = now;
        }
        readings.add((draft: draft, alert: alert));
      case HcKind.weight:
        final kg = record.weightKg;
        if (kg == null || kg < 20 || kg > 400) {
          continue;
        }
        final day = _localDay(record.time, zoneOffset);
        weights.add(
          PlannedWeight(
            day: isoDate(day),
            kg: kg,
            externalId: record.id,
            updatedAt: record.time,
            deviceName: record.deviceName,
          ),
        );
      case HcKind.steps || HcKind.sleep || HcKind.restingHeartRate:
        break;
    }
  }
  final days = dailyTotals(fresh, zoneOffset);
  final today = _localDay(now, zoneOffset);
  final yesterday = today.subtract(const Duration(days: 1));
  return PlannedSync(
    readings: readings,
    weights: weights,
    days: days,
    lastBpAlert: lastBpAlert,
    lastGlucoseAlert: lastGlucoseAlert,
    sleepMinutes: days[yesterday]?.sleepMinutes,
  );
}

/// The morning notification body. Arabic is the default.
String morningSummary({
  required int? sleepMinutes,
  required List<ReadingDraft> overnight,
  bool arabic = true,
}) {
  final sleep = sleepMinutes == null
      ? (arabic ? 'لا بيانات نوم' : 'No sleep data')
      : sleepLabel(sleepMinutes, arabic: arabic);
  final head = arabic ? 'نوم الليلة الماضية' : "Last night's sleep";
  if (overnight.isEmpty) {
    final none = arabic ? 'لا قراءات ليلية' : 'No overnight readings';
    return '$head: $sleep. $none.';
  }
  final title = arabic ? 'قراءات الليل' : 'Overnight readings';
  final lines = <String>[
    for (final draft in overnight)
      '${_figure(draft)} ${draft.classify().category.wire}',
  ];
  return '$head: $sleep. $title: ${lines.join('، ')}.';
}

String _figure(ReadingDraft draft) {
  if (draft.kind == ReadingKind.bloodPressure) {
    return '${draft.systolic}/${draft.diastolic}';
  }
  return '${draft.glucoseMgdl}';
}
