import '../../health/domain/reading.dart';

/// Dietitian report (v2): everything comes from the phone's own tables and
/// nothing is uploaded. A day without a known value is counted as unknown,
/// never as zero.

class ReportWeight {
  const ReportWeight(this.day, this.kg);

  final DateTime day;
  final double kg;
}

class ReportReading {
  const ReportReading({
    required this.kind,
    required this.category,
    required this.measuredAt,
    this.systolic,
    this.diastolic,
    this.glucoseMgdl,
    this.glucoseContext,
  });

  final ReadingKind kind;
  final ReadingCategory category;
  final DateTime measuredAt;
  final int? systolic;
  final int? diastolic;
  final int? glucoseMgdl;
  final GlucoseContext? glucoseContext;
}

class ReportDay {
  const ReportDay({
    required this.day,
    required this.logCount,
    this.status,
    this.kcal,
    this.targetKcal,
    this.sodiumMg,
    this.sugarsG,
    this.saturatedFatG,
    this.fiberG,
  });

  final DateTime day;
  final int logCount;
  final String? status;
  final double? kcal;
  final double? targetKcal;
  final double? sodiumMg;
  final double? sugarsG;
  final double? saturatedFatG;
  final double? fiberG;
}

class ReportProfile {
  const ReportProfile({
    required this.goalType,
    required this.conditions,
    this.sex,
    this.heightCm,
    this.targetKcal,
  });

  final String goalType;
  final List<String> conditions;
  final String? sex;
  final double? heightCm;
  final int? targetKcal;
}

class ReportInputs {
  const ReportInputs({
    required this.from,
    required this.to,
    required this.profile,
    required this.weights,
    required this.readings,
    required this.days,
    required this.mealNames,
    this.lessonsCompleted,
  });

  final DateTime from;
  final DateTime to;
  final ReportProfile profile;
  final List<ReportWeight> weights;
  final List<ReportReading> readings;
  final List<ReportDay> days;

  /// One entry per confirmed meal log in the period.
  final List<String> mealNames;
  final int? lessonsCompleted;
}

/// Mean over the known values, with how many days were known and unknown.
class NutrientMean {
  const NutrientMean({required this.known, required this.unknown, this.mean});

  final double? mean;
  final int known;
  final int unknown;
}

class DietitianReport {
  const DietitianReport({
    required this.from,
    required this.to,
    required this.periodDays,
    required this.profile,
    required this.weights,
    required this.bpCount,
    required this.bpCategories,
    required this.glucoseCount,
    required this.glucoseCategories,
    required this.loggedDays,
    required this.achievedDays,
    required this.partialDays,
    required this.notAchievedDays,
    required this.energy,
    required this.sodium,
    required this.sugars,
    required this.saturatedFat,
    required this.fiber,
    required this.topMeals,
    this.weightChangeKg,
    this.meanSystolic,
    this.meanDiastolic,
    this.meanGlucose,
    this.meanFastingGlucose,
    this.meanTargetKcal,
    this.lessonsCompleted,
  });

  final DateTime from;
  final DateTime to;
  final int periodDays;
  final ReportProfile profile;
  final List<ReportWeight> weights;
  final double? weightChangeKg;
  final int bpCount;
  final double? meanSystolic;
  final double? meanDiastolic;
  final Map<ReadingCategory, int> bpCategories;
  final int glucoseCount;
  final double? meanGlucose;
  final double? meanFastingGlucose;
  final Map<ReadingCategory, int> glucoseCategories;
  final int loggedDays;
  final int achievedDays;
  final int partialDays;
  final int notAchievedDays;
  final NutrientMean energy;
  final double? meanTargetKcal;
  final NutrientMean sodium;
  final NutrientMean sugars;
  final NutrientMean saturatedFat;
  final NutrientMean fiber;
  final List<(String, int)> topMeals;
  final int? lessonsCompleted;

  /// Share of logged days whose calories and limits were achieved, or null
  /// when nothing was logged.
  double? get adherenceRate =>
      loggedDays == 0 ? null : achievedDays / loggedDays;
}

const reportTopMeals = 5;

double? _mean(Iterable<num> values) {
  final list = values.toList();
  if (list.isEmpty) {
    return null;
  }
  return list.fold<double>(0, (sum, value) => sum + value) / list.length;
}

NutrientMean _nutrient(
  List<ReportDay> logged,
  double? Function(ReportDay) pick,
) {
  final known = <double>[
    for (final day in logged)
      if (pick(day) case final double value) value,
  ];
  return NutrientMean(
    mean: _mean(known),
    known: known.length,
    unknown: logged.length - known.length,
  );
}

Map<ReadingCategory, int> _categories(Iterable<ReportReading> readings) {
  final counts = <ReadingCategory, int>{};
  for (final reading in readings) {
    counts[reading.category] = (counts[reading.category] ?? 0) + 1;
  }
  return counts;
}

bool _inPeriod(DateTime moment, DateTime from, DateTime to) {
  final day = DateTime(moment.year, moment.month, moment.day);
  return !day.isBefore(from) && !day.isAfter(to);
}

/// Pure: the report for [inputs]. Rows outside the period are ignored.
DietitianReport assembleReport(ReportInputs inputs) {
  final from = DateTime(inputs.from.year, inputs.from.month, inputs.from.day);
  final to = DateTime(inputs.to.year, inputs.to.month, inputs.to.day);
  final weights =
      inputs.weights.where((w) => _inPeriod(w.day, from, to)).toList()
        ..sort((a, b) => a.day.compareTo(b.day));
  final readings = inputs.readings
      .where((r) => _inPeriod(r.measuredAt, from, to))
      .toList();
  final bp = readings
      .where(
        (r) =>
            r.kind == ReadingKind.bloodPressure &&
            r.systolic != null &&
            r.diastolic != null,
      )
      .toList();
  final glucose = readings
      .where((r) => r.kind == ReadingKind.glucose && r.glucoseMgdl != null)
      .toList();
  final logged = inputs.days
      .where((d) => _inPeriod(d.day, from, to) && d.logCount > 0)
      .toList();
  final counts = <String, int>{};
  for (final name in inputs.mealNames) {
    counts[name] = (counts[name] ?? 0) + 1;
  }
  final top = counts.entries.toList()
    ..sort((a, b) {
      final byCount = b.value.compareTo(a.value);
      return byCount != 0 ? byCount : a.key.compareTo(b.key);
    });

  return DietitianReport(
    from: from,
    to: to,
    periodDays: to.difference(from).inDays + 1,
    profile: inputs.profile,
    weights: weights,
    weightChangeKg: weights.length < 2
        ? null
        : weights.last.kg - weights.first.kg,
    bpCount: bp.length,
    meanSystolic: _mean(bp.map((r) => r.systolic!)),
    meanDiastolic: _mean(bp.map((r) => r.diastolic!)),
    bpCategories: _categories(bp),
    glucoseCount: glucose.length,
    meanGlucose: _mean(glucose.map((r) => r.glucoseMgdl!)),
    meanFastingGlucose: _mean(
      glucose
          .where((r) => r.glucoseContext == GlucoseContext.fasting)
          .map((r) => r.glucoseMgdl!),
    ),
    glucoseCategories: _categories(glucose),
    loggedDays: logged.length,
    achievedDays: logged.where((d) => d.status == 'ACHIEVED').length,
    partialDays: logged.where((d) => d.status == 'PARTIAL').length,
    notAchievedDays: logged.where((d) => d.status == 'NOT_ACHIEVED').length,
    energy: _nutrient(logged, (d) => d.kcal),
    meanTargetKcal: _mean(logged.map((d) => d.targetKcal).nonNulls),
    sodium: _nutrient(logged, (d) => d.sodiumMg),
    sugars: _nutrient(logged, (d) => d.sugarsG),
    saturatedFat: _nutrient(logged, (d) => d.saturatedFatG),
    fiber: _nutrient(logged, (d) => d.fiberG),
    topMeals: <(String, int)>[
      for (final entry in top.take(reportTopMeals)) (entry.key, entry.value),
    ],
    lessonsCompleted: inputs.lessonsCompleted,
  );
}
