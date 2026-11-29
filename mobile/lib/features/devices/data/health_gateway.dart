import '../domain/health_sync.dart';

/// The Health Connect types the app can read. The plugin maps these.
enum HcType { bloodPressure, glucose, heartRate, sleep, steps, weight }

/// What the devices screen and the sync need from Health Connect.
abstract interface class HealthGateway {
  Future<HcAvailability> availability();

  /// Asks for [types]. True when every one of them was granted.
  Future<bool> request(Set<HcType> types);

  /// Changes since [since] (null reads the last 7 days).
  Future<List<HcRecord>> changes({
    required DateTime? since,
    required Set<HcType> types,
  });

  Future<void> revoke();
}

/// Health Connect is not on this phone. The screen links to its store page.
const healthConnectStore =
    'https://play.google.com/store/apps/details?id=com.google.android.apps.healthdata';
