import 'package:health/health.dart';

import '../domain/health_sync.dart';
import 'health_gateway.dart';

/// Health Connect through the `health` package. iOS is not a target; a missing
/// SDK is reported as [HcAvailability.missing].
class PluginHealthGateway implements HealthGateway {
  PluginHealthGateway({Health? health}) : _health = health ?? Health();

  final Health _health;

  static const _types = <HcType, List<HealthDataType>>{
    HcType.bloodPressure: <HealthDataType>[
      HealthDataType.BLOOD_PRESSURE_SYSTOLIC,
      HealthDataType.BLOOD_PRESSURE_DIASTOLIC,
    ],
    HcType.glucose: <HealthDataType>[HealthDataType.BLOOD_GLUCOSE],
    HcType.heartRate: <HealthDataType>[
      HealthDataType.HEART_RATE,
      HealthDataType.RESTING_HEART_RATE,
    ],
    HcType.sleep: <HealthDataType>[HealthDataType.SLEEP_SESSION],
    HcType.steps: <HealthDataType>[HealthDataType.STEPS],
    HcType.weight: <HealthDataType>[HealthDataType.WEIGHT],
  };

  @override
  Future<HcAvailability> availability() async {
    final status = await _health.getHealthConnectSdkStatus();
    return status == HealthConnectSdkStatus.sdkAvailable
        ? HcAvailability.available
        : HcAvailability.missing;
  }

  @override
  Future<bool> request(Set<HcType> types) async {
    final asked = <HealthDataType>[
      for (final type in types) ..._types[type] ?? const <HealthDataType>[],
    ];
    if (asked.isEmpty) {
      return false;
    }
    final granted = await _health.requestAuthorization(asked);
    if (granted) {
      try {
        await _health.requestHealthDataInBackgroundAuthorization();
      } on Object {
        // Foreground sync still works when background access is refused.
      }
    }
    return granted;
  }

  @override
  Future<List<HcRecord>> changes({
    required DateTime? since,
    required Set<HcType> types,
  }) async {
    final asked = <HealthDataType>[
      for (final type in types) ..._types[type] ?? const <HealthDataType>[],
    ];
    if (asked.isEmpty) {
      return const <HcRecord>[];
    }
    final end = DateTime.now();
    final start = since ?? end.subtract(const Duration(days: 7));
    final points = await _health.getHealthDataFromTypes(
      types: asked,
      startTime: start,
      endTime: end,
    );
    return _records(points);
  }

  @override
  Future<void> revoke() async {
    await _health.revokePermissions();
  }
}

/// Systolic and diastolic samples that share a time become one reading.
List<HcRecord> recordsFromPoints(List<HealthDataPoint> points) {
  final pending = <String, HealthDataPoint>{};
  final records = <HcRecord>[];
  for (final point in points) {
    final value = point.value;
    if (value is! NumericHealthValue) {
      continue;
    }
    final number = value.numericValue.toDouble();
    final device = point.deviceModel ?? point.sourceName;
    switch (point.type) {
      case HealthDataType.BLOOD_PRESSURE_SYSTOLIC ||
          HealthDataType.BLOOD_PRESSURE_DIASTOLIC:
        final key = '${point.dateFrom.toIso8601String()}|$device';
        final other = pending.remove(key);
        if (other == null) {
          pending[key] = point;
          continue;
        }
        final systolic = point.type == HealthDataType.BLOOD_PRESSURE_SYSTOLIC
            ? number
            : (other.value as NumericHealthValue).numericValue.toDouble();
        final diastolic = point.type == HealthDataType.BLOOD_PRESSURE_DIASTOLIC
            ? number
            : (other.value as NumericHealthValue).numericValue.toDouble();
        records.add(
          HcRecord(
            id: '${point.uuid}|${other.uuid}',
            kind: HcKind.bloodPressure,
            time: point.dateFrom,
            deviceName: device,
            systolic: systolic.round(),
            diastolic: diastolic.round(),
          ),
        );
      case HealthDataType.BLOOD_GLUCOSE:
        final relation = point.metadata?['relationToMeal'] as String?;
        records.add(
          HcRecord(
            id: point.uuid,
            kind: HcKind.glucose,
            time: point.dateFrom,
            deviceName: device,
            glucose: number,
            glucoseUnit: point.unit == HealthDataUnit.MILLIMOLES_PER_LITER
                ? 'mmol/L'
                : 'mg/dL',
            mealRelation: relation,
          ),
        );
      case HealthDataType.WEIGHT:
        records.add(
          HcRecord(
            id: point.uuid,
            kind: HcKind.weight,
            time: point.dateFrom,
            deviceName: device,
            weightKg: number,
          ),
        );
      case HealthDataType.STEPS:
        records.add(
          HcRecord(
            id: point.uuid,
            kind: HcKind.steps,
            time: point.dateFrom,
            deviceName: device,
            steps: number.round(),
          ),
        );
      case HealthDataType.SLEEP_SESSION:
        records.add(
          HcRecord(
            id: point.uuid,
            kind: HcKind.sleep,
            time: point.dateFrom,
            deviceName: device,
            sleepMinutes: point.dateTo.difference(point.dateFrom).inMinutes,
          ),
        );
      case HealthDataType.RESTING_HEART_RATE:
        records.add(
          HcRecord(
            id: point.uuid,
            kind: HcKind.restingHeartRate,
            time: point.dateFrom,
            deviceName: device,
            restingHr: number.round(),
          ),
        );
      default:
        break;
    }
  }
  return records;
}

List<HcRecord> _records(List<HealthDataPoint> points) =>
    recordsFromPoints(points);
