import 'package:flutter_test/flutter_test.dart';
import 'package:nutriguide/features/health/domain/reading.dart';

/// The phone classifies a reading before the server answers; it must agree
/// with backend/app/services/health_readings.py.
void main() {
  test('blood pressure follows AHA/ACC 2017', () {
    expect(classifyBloodPressure(118, 76).category, ReadingCategory.bpNormal);
    expect(classifyBloodPressure(124, 78).category, ReadingCategory.bpElevated);
    expect(classifyBloodPressure(132, 70).category, ReadingCategory.bpStage1);
    expect(classifyBloodPressure(118, 82).category, ReadingCategory.bpStage1);
    expect(classifyBloodPressure(140, 70).category, ReadingCategory.bpStage2);
    expect(classifyBloodPressure(180, 110).category, ReadingCategory.bpStage2);
    expect(classifyBloodPressure(180, 110).urgent, isFalse);
    final crisis = classifyBloodPressure(181, 100);
    expect(crisis.category, ReadingCategory.bpCrisis);
    expect(crisis.urgent, isTrue);
    expect(classifyBloodPressure(150, 121).urgent, isTrue);
  });

  test('glucose follows the ADA targets for its context', () {
    expect(
      classifyGlucose(100, GlucoseContext.fasting).category,
      ReadingCategory.glucoseInTarget,
    );
    expect(
      classifyGlucose(75, GlucoseContext.beforeMeal).category,
      ReadingCategory.glucoseBelowTarget,
    );
    expect(
      classifyGlucose(131, GlucoseContext.fasting).category,
      ReadingCategory.glucoseAboveTarget,
    );
    expect(
      classifyGlucose(179, GlucoseContext.afterMeal2h).category,
      ReadingCategory.glucoseInTarget,
    );
    expect(
      classifyGlucose(180, GlucoseContext.random).category,
      ReadingCategory.glucoseAboveTarget,
    );
    final low = classifyGlucose(60, GlucoseContext.random);
    expect(low.category, ReadingCategory.glucoseLow);
    expect(low.urgent, isFalse);
    expect(classifyGlucose(53, GlucoseContext.fasting).urgent, isTrue);
    expect(classifyGlucose(250, GlucoseContext.afterMeal2h).urgent, isFalse);
    final high = classifyGlucose(251, GlucoseContext.afterMeal2h);
    expect(high.category, ReadingCategory.glucoseHigh);
    expect(high.urgent, isTrue);
  });

  test('a draft reports the problems the server would refuse', () {
    final now = DateTime(2026, 11, 20, 9);
    expect(
      ReadingDraft.bloodPressure(
        systolic: 120,
        diastolic: 80,
        measuredAt: now,
      ).problem(now),
      isNull,
    );
    expect(
      ReadingDraft.bloodPressure(
        systolic: 120,
        diastolic: 80,
        measuredAt: now.add(const Duration(hours: 1)),
      ).problem(now),
      'FUTURE',
    );
    expect(
      ReadingDraft.bloodPressure(
        systolic: 80,
        diastolic: 80,
        measuredAt: now,
      ).problem(now),
      'SYSTOLIC_NOT_ABOVE',
    );
    expect(
      ReadingDraft.bloodPressure(
        systolic: 120,
        diastolic: 80,
        pulse: 240,
        measuredAt: now,
      ).problem(now),
      'RANGE',
    );
    expect(
      ReadingDraft.glucose(
        glucoseMgdl: 700,
        glucoseContext: GlucoseContext.random,
        measuredAt: now,
      ).problem(now),
      'RANGE',
    );
  });

  test('unknown wire values fall back safely', () {
    expect(ReadingKind.fromWire('GLUCOSE'), ReadingKind.glucose);
    expect(ReadingKind.fromWire(''), ReadingKind.bloodPressure);
    expect(
      GlucoseContext.fromWire('AFTER_MEAL_2H'),
      GlucoseContext.afterMeal2h,
    );
    expect(GlucoseContext.fromWire(null), isNull);
    expect(ReadingCategory.fromWire('GLUCOSE_HIGH').tone, ReadingTone.danger);
  });
}
