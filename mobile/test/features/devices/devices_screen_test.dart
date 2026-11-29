import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutriguide/features/devices/data/health_gateway.dart';
import 'package:nutriguide/features/devices/domain/health_sync.dart';
import 'package:nutriguide/features/devices/presentation/devices_screen.dart';

import '../../support/pump_app.dart';
import '../../support/pump_screen.dart';

class _FakeGateway implements HealthGateway {
  _FakeGateway(this._availability, {this.grant = true});

  final HcAvailability _availability;
  final bool grant;
  var revoked = false;

  @override
  Future<HcAvailability> availability() async => _availability;

  @override
  Future<bool> request(Set<HcType> types) async => grant;

  @override
  Future<List<HcRecord>> changes({
    required DateTime? since,
    required Set<HcType> types,
  }) async => const <HcRecord>[];

  @override
  Future<void> revoke() async {
    revoked = true;
  }
}

void main() {
  testNutriguide('a missing Health Connect offers the store', (tester) async {
    var opened = false;
    await pumpScreen(
      tester,
      DevicesScreen(
        gateway: _FakeGateway(HcAvailability.missing),
        onOpenStore: () async {
          opened = true;
        },
      ),
    );
    expect(find.byKey(const Key('devices-missing')), findsOneWidget);
    expect(find.byKey(const Key('devices-notice')), findsOneWidget);
    await tester.tap(find.byKey(const Key('devices-install')));
    await tester.pumpAndSettle();
    expect(opened, isTrue);
  });

  testNutriguide('connect, then the types, sync and disconnect', (
    tester,
  ) async {
    final gateway = _FakeGateway(HcAvailability.available);
    var synced = false;
    await pumpScreen(
      tester,
      DevicesScreen(
        gateway: gateway,
        lastSync: DateTime.utc(2026, 11, 29, 8),
        onSync: () async {
          synced = true;
        },
      ),
    );
    expect(find.byKey(const Key('devices-connect')), findsOneWidget);
    await tester.tap(find.byKey(const Key('devices-connect')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('devices-type-bloodPressure')), findsOneWidget);
    expect(find.byKey(const Key('devices-last-sync')), findsOneWidget);
    await tester.tap(find.byKey(const Key('devices-sync')));
    await tester.pumpAndSettle();
    expect(synced, isTrue);
    await tester.scrollUntilVisible(
      find.byKey(const Key('devices-disconnect')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('devices-disconnect')));
    await tester.pumpAndSettle();
    expect(gateway.revoked, isTrue);
    expect(find.byKey(const Key('devices-connect')), findsOneWidget);
  });

  testNutriguide('a refused permission stays on the connect button', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      DevicesScreen(
        gateway: _FakeGateway(HcAvailability.available, grant: false),
      ),
    );
    await tester.tap(find.byKey(const Key('devices-connect')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('devices-connect')), findsOneWidget);
    expect(find.byKey(const Key('devices-sync')), findsNothing);
  });
}
