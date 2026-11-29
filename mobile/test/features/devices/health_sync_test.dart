import 'package:flutter_test/flutter_test.dart';
import 'package:nutriguide/features/devices/domain/health_sync.dart';
import 'package:nutriguide/features/health/domain/reading.dart';

HcRecord glucose(String id, double value, String unit, [String? meal]) {
  return HcRecord(
    id: id,
    kind: HcKind.glucose,
    time: DateTime.utc(2026, 11, 29, 8),
    glucose: value,
    glucoseUnit: unit,
    mealRelation: meal,
  );
}

void main() {
  test('mmol/L becomes mg/dL and the meal relation maps, else RANDOM', () {
    expect(glucoseMgdl(glucose('a', 5.6, 'mmol/L')), 101);
    expect(glucoseMgdl(glucose('b', 110, 'mg/dL')), 110);
    expect(glucoseMgdl(glucose('c', 5, 'unknown')), isNull);
    expect(glucoseContextOf('FASTING'), GlucoseContext.fasting);
    expect(glucoseContextOf('BEFORE_MEAL'), GlucoseContext.beforeMeal);
    expect(glucoseContextOf('AFTER_MEAL'), GlucoseContext.afterMeal2h);
    expect(glucoseContextOf(null), GlucoseContext.random);
    expect(glucoseContextOf('SNACK'), GlucoseContext.random);
  });

  test('the same Health Connect id is kept once', () {
    final first = glucose('same', 90, 'mg/dL');
    final kept = dedupe(<HcRecord>[
      first,
      first,
      glucose('other', 90, 'mg/dL'),
    ], <String>{});
    expect(kept.map((HcRecord record) => record.id), <String>['same', 'other']);
    expect(dedupe(<HcRecord>[first], <String>{'same'}), isEmpty);
  });

  test('steps and sleep add up on the user\'s local day', () {
    final morning = DateTime.utc(2026, 11, 28, 23, 30); // 01:30 in UTC+2
    final records = <HcRecord>[
      HcRecord(id: 's1', kind: HcKind.steps, time: morning, steps: 1000),
      HcRecord(
        id: 's2',
        kind: HcKind.steps,
        time: DateTime.utc(2026, 11, 29, 10),
        steps: 500,
      ),
      HcRecord(
        id: 'z',
        kind: HcKind.sleep,
        time: DateTime.utc(2026, 11, 28, 20),
        sleepMinutes: 400,
      ),
      HcRecord(
        id: 'h',
        kind: HcKind.restingHeartRate,
        time: DateTime.utc(2026, 11, 29, 6),
        restingHr: 58,
      ),
    ];
    final days = dailyTotals(records, const Duration(hours: 2));
    final today = days[DateTime.utc(2026, 11, 29)]!;
    expect(today.steps, 1500);
    expect(today.sleepMinutes, isNull);
    expect(today.restingHr, 58);
    expect(days[DateTime.utc(2026, 11, 28)]!.sleepMinutes, 400);
  });

  test(
    'an alert fires for a new stage 2 or urgent reading, then waits 6 hours',
    () {
      final now = DateTime.utc(2026, 11, 29, 12);
      final stage2 = classifyBloodPressure(150, 95);
      expect(
        shouldAlert(
          classification: stage2,
          measuredAt: now.subtract(const Duration(minutes: 2)),
          now: now,
          lastAlertAt: null,
        ),
        isTrue,
      );
      expect(
        shouldAlert(
          classification: stage2,
          measuredAt: now,
          now: now,
          lastAlertAt: now.subtract(const Duration(hours: 5)),
        ),
        isFalse,
      );
      expect(
        shouldAlert(
          classification: stage2,
          measuredAt: now.subtract(const Duration(hours: 25)),
          now: now,
          lastAlertAt: null,
        ),
        isFalse,
      );
      expect(
        shouldAlert(
          classification: classifyBloodPressure(118, 76),
          measuredAt: now,
          now: now,
          lastAlertAt: null,
        ),
        isFalse,
      );
      expect(
        shouldAlert(
          classification: classifyGlucose(40, GlucoseContext.random),
          measuredAt: now,
          now: now,
          lastAlertAt: now.subtract(const Duration(hours: 7)),
        ),
        isTrue,
      );
    },
  );

  test(
    'a high reading is planned once, and a drink of sleep is a day total',
    () {
      final now = DateTime.utc(2026, 11, 29, 8);
      final seen = <String>{};
      final planned = planHealthSync(
        records: <HcRecord>[
          HcRecord(
            id: 'bp-1',
            kind: HcKind.bloodPressure,
            time: now.subtract(const Duration(minutes: 5)),
            deviceName: 'watch',
            systolic: 164,
            diastolic: 102,
          ),
          HcRecord(
            id: 'bp-1',
            kind: HcKind.bloodPressure,
            time: now,
            systolic: 164,
            diastolic: 102,
          ),
        ],
        seen: seen,
        now: now,
        zoneOffset: const Duration(hours: 2),
      );
      expect(planned.readings, hasLength(1));
      expect(planned.readings.single.alert, isTrue);
      expect(planned.readings.single.draft.deviceName, 'watch');
      expect(planned.readings.single.draft.source, 'HEALTH_CONNECT');
      final again = planHealthSync(
        records: <HcRecord>[
          HcRecord(
            id: 'bp-1',
            kind: HcKind.bloodPressure,
            time: now,
            systolic: 164,
            diastolic: 102,
          ),
        ],
        seen: seen,
        now: now.add(const Duration(minutes: 1)),
        zoneOffset: const Duration(hours: 2),
        lastBpAlert: planned.lastBpAlert,
      );
      expect(again.readings, isEmpty);
    },
  );
}
