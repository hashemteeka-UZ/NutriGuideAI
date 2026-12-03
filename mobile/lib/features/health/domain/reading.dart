/// Blood-pressure and glucose readings (API 1.3.0, `/health-readings`).
library;

enum ReadingKind {
  bloodPressure('BLOOD_PRESSURE'),
  glucose('GLUCOSE');

  const ReadingKind(this.wire);

  final String wire;

  static ReadingKind fromWire(String value) {
    return value == 'GLUCOSE' ? ReadingKind.glucose : ReadingKind.bloodPressure;
  }
}

enum GlucoseContext {
  fasting('FASTING'),
  beforeMeal('BEFORE_MEAL'),
  afterMeal2h('AFTER_MEAL_2H'),
  random('RANDOM');

  const GlucoseContext(this.wire);

  final String wire;

  static GlucoseContext? fromWire(String? value) {
    for (final context in values) {
      if (context.wire == value) {
        return context;
      }
    }
    return null;
  }
}

/// How a reading compares with the guideline. [tone] picks the pill colour.
enum ReadingCategory {
  bpNormal('BP_NORMAL', ReadingTone.good),
  bpElevated('BP_ELEVATED', ReadingTone.watch),
  bpStage1('BP_STAGE_1', ReadingTone.high),
  bpStage2('BP_STAGE_2', ReadingTone.danger),
  bpCrisis('BP_CRISIS', ReadingTone.danger),
  glucoseLow('GLUCOSE_LOW', ReadingTone.danger),
  glucoseBelowTarget('GLUCOSE_BELOW_TARGET', ReadingTone.watch),
  glucoseInTarget('GLUCOSE_IN_TARGET', ReadingTone.good),
  glucoseAboveTarget('GLUCOSE_ABOVE_TARGET', ReadingTone.high),
  glucoseHigh('GLUCOSE_HIGH', ReadingTone.danger);

  const ReadingCategory(this.wire, this.tone);

  final String wire;
  final ReadingTone tone;

  static ReadingCategory fromWire(String value) {
    for (final category in values) {
      if (category.wire == value) {
        return category;
      }
    }
    return ReadingCategory.bpNormal;
  }
}

enum ReadingTone { good, watch, high, danger }

/// The server's limits (backend/app/services/health_readings.py): blood
/// pressure per AHA/ACC 2017, unchanged in the 2025 AHA/ACC guideline;
/// glucose per the ADA Standards of Care.
const bpCrisisSystolic = 180;
const bpCrisisDiastolic = 120;
const bpStage2Systolic = 140;
const bpStage2Diastolic = 90;
const bpStage1Systolic = 130;
const bpStage1Diastolic = 80;
const bpElevatedSystolic = 120;
const glucoseUrgentLow = 54;
const glucoseLow = 70;
const glucoseFastingMin = 80;
const glucoseFastingMax = 130;
const glucoseAfterMealMax = 180;
const glucoseUrgentHigh = 250;

/// The ranges the API accepts.
const systolicMin = 60;
const systolicMax = 260;
const diastolicMin = 30;
const diastolicMax = 160;
const pulseMin = 30;
const pulseMax = 220;
const glucoseMin = 20;
const glucoseMax = 600;

typedef Classification = ({ReadingCategory category, bool urgent});

Classification classifyBloodPressure(int systolic, int diastolic) {
  if (systolic > bpCrisisSystolic || diastolic > bpCrisisDiastolic) {
    return (category: ReadingCategory.bpCrisis, urgent: true);
  }
  if (systolic >= bpStage2Systolic || diastolic >= bpStage2Diastolic) {
    return (category: ReadingCategory.bpStage2, urgent: false);
  }
  if (systolic >= bpStage1Systolic || diastolic >= bpStage1Diastolic) {
    return (category: ReadingCategory.bpStage1, urgent: false);
  }
  if (systolic >= bpElevatedSystolic) {
    return (category: ReadingCategory.bpElevated, urgent: false);
  }
  return (category: ReadingCategory.bpNormal, urgent: false);
}

/// RANDOM has no ADA target; it is judged like a reading after a meal.
Classification classifyGlucose(int mgdl, GlucoseContext context) {
  if (mgdl < glucoseLow) {
    return (
      category: ReadingCategory.glucoseLow,
      urgent: mgdl < glucoseUrgentLow,
    );
  }
  if (mgdl > glucoseUrgentHigh) {
    return (category: ReadingCategory.glucoseHigh, urgent: true);
  }
  if (context == GlucoseContext.fasting ||
      context == GlucoseContext.beforeMeal) {
    if (mgdl < glucoseFastingMin) {
      return (category: ReadingCategory.glucoseBelowTarget, urgent: false);
    }
    if (mgdl > glucoseFastingMax) {
      return (category: ReadingCategory.glucoseAboveTarget, urgent: false);
    }
    return (category: ReadingCategory.glucoseInTarget, urgent: false);
  }
  if (mgdl >= glucoseAfterMealMax) {
    return (category: ReadingCategory.glucoseAboveTarget, urgent: false);
  }
  return (category: ReadingCategory.glucoseInTarget, urgent: false);
}

/// What the user enters in the reading sheet.
class ReadingDraft {
  const ReadingDraft.bloodPressure({
    required int this.systolic,
    required int this.diastolic,
    required this.measuredAt,
    this.pulse,
    this.note,
    this.source = 'MANUAL',
    this.externalId,
    this.deviceName,
  }) : kind = ReadingKind.bloodPressure,
       glucoseMgdl = null,
       glucoseContext = null;

  const ReadingDraft.glucose({
    required int this.glucoseMgdl,
    required GlucoseContext this.glucoseContext,
    required this.measuredAt,
    this.note,
    this.source = 'MANUAL',
    this.externalId,
    this.deviceName,
  }) : kind = ReadingKind.glucose,
       systolic = null,
       diastolic = null,
       pulse = null;

  final ReadingKind kind;
  final int? systolic;
  final int? diastolic;
  final int? pulse;
  final int? glucoseMgdl;
  final GlucoseContext? glucoseContext;
  final DateTime measuredAt;
  final String? note;

  /// MANUAL or HEALTH_CONNECT.
  final String source;
  final String? externalId;
  final String? deviceName;

  /// The server's checks, so a reading is never queued only to be refused.
  /// Null when valid, else a code the sheet translates.
  String? problem(DateTime now) {
    if (measuredAt.isAfter(now.add(const Duration(minutes: 5)))) {
      return 'FUTURE';
    }
    if (kind == ReadingKind.bloodPressure) {
      final sys = systolic!;
      final dia = diastolic!;
      if (sys < systolicMin ||
          sys > systolicMax ||
          dia < diastolicMin ||
          dia > diastolicMax) {
        return 'RANGE';
      }
      if (sys <= dia) {
        return 'SYSTOLIC_NOT_ABOVE';
      }
      final beat = pulse;
      if (beat != null && (beat < pulseMin || beat > pulseMax)) {
        return 'RANGE';
      }
      return null;
    }
    final value = glucoseMgdl!;
    if (value < glucoseMin || value > glucoseMax) {
      return 'RANGE';
    }
    return null;
  }

  Classification classify() {
    if (kind == ReadingKind.bloodPressure) {
      return classifyBloodPressure(systolic!, diastolic!);
    }
    return classifyGlucose(glucoseMgdl!, glucoseContext!);
  }
}

/// One stored reading.
class HealthReading {
  const HealthReading({
    required this.clientUuid,
    required this.kind,
    required this.measuredAt,
    required this.category,
    required this.urgent,
    required this.pending,
    required this.rejected,
    this.systolic,
    this.diastolic,
    this.pulse,
    this.glucoseMgdl,
    this.glucoseContext,
    this.note,
    this.source = 'MANUAL',
    this.deviceName,
  });

  final String clientUuid;
  final ReadingKind kind;
  final DateTime measuredAt;
  final ReadingCategory category;
  final bool urgent;

  /// Waiting in the outbox.
  final bool pending;

  /// The server refused it; shown until the user edits or deletes it.
  final bool rejected;
  final int? systolic;
  final int? diastolic;
  final int? pulse;
  final int? glucoseMgdl;
  final GlucoseContext? glucoseContext;
  final String? note;
  final String source;
  final String? deviceName;

  /// The main figure: «128/82» or «110».
  String get value => kind == ReadingKind.bloodPressure
      ? '$systolic/$diastolic'
      : '$glucoseMgdl';
}

/// `GET /health-readings/insights`: observations, never a diagnosis.
class ReadingInsights {
  const ReadingInsights({required this.days, this.bloodPressure, this.glucose});

  final int days;
  final SodiumPressure? bloodPressure;
  final List<CarbBand>? glucose;
}

class SodiumPressure {
  const SodiumPressure({
    required this.sodiumLimitMg,
    required this.overMean,
    required this.overN,
    required this.withinMean,
    required this.withinN,
  });

  final double sodiumLimitMg;
  final double overMean;
  final int overN;
  final double withinMean;
  final int withinN;
}

class CarbBand {
  const CarbBand({
    required this.carbMinG,
    required this.carbMaxG,
    required this.meanGlucose,
    required this.n,
  });

  final double carbMinG;
  final double carbMaxG;
  final double meanGlucose;
  final int n;
}

/// One day of the chart: the mean reading and the day's sodium or carbs.
class ReadingDay {
  const ReadingDay({required this.date, this.high, this.low, this.intake});

  final DateTime date;

  /// Mean systolic, or mean glucose.
  final double? high;

  /// Mean diastolic; null for glucose.
  final double? low;

  /// Logged sodium (mg) for blood pressure, carbohydrate (g) for glucose.
  final double? intake;
}

class HealthException implements Exception {
  const HealthException(this.code, {this.network = false});

  final String code;
  final bool network;

  @override
  String toString() => 'HealthException($code)';
}
