import '../domain/health_sync.dart';
import 'health_gateway.dart';

/// Debug stand-in for the Health Connect toolbox. One stable high reading,
/// so «مزامنة الآن» shows it once and the second sync stays quiet.
class SampleHealthGateway implements HealthGateway {
  const SampleHealthGateway();

  @override
  Future<HcAvailability> availability() async => HcAvailability.available;

  @override
  Future<bool> request(Set<HcType> types) async => types.isNotEmpty;

  @override
  Future<void> revoke() async {}

  @override
  Future<List<HcRecord>> changes({
    required DateTime? since,
    required Set<HcType> types,
  }) async {
    final now = DateTime.now();
    return <HcRecord>[
      if (types.contains(HcType.bloodPressure))
        HcRecord(
          id: 'sample-bp',
          kind: HcKind.bloodPressure,
          time: now.subtract(const Duration(minutes: 2)),
          deviceName: 'عيّنة',
          systolic: 164,
          diastolic: 102,
          heartRate: 88,
        ),
      if (types.contains(HcType.sleep))
        HcRecord(
          id: 'sample-sleep',
          kind: HcKind.sleep,
          time: now.subtract(const Duration(hours: 10)),
          deviceName: 'عيّنة',
          sleepMinutes: 430,
        ),
    ];
  }
}
