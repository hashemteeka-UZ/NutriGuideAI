import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutriguide/core/l10n/app_localizations_ar.dart';
import 'package:nutriguide/features/plan/data/user_context.dart';
import 'package:nutriguide/features/plan/domain/cached_user.dart';
import 'package:nutriguide/features/plan/presentation/plan_format.dart';
import 'package:nutriguide/features/ramadan/data/ramadan_controller.dart';
import 'package:nutriguide/features/ramadan/domain/ramadan.dart';
import 'package:nutriguide/features/ramadan/presentation/ramadan_screen.dart';
import 'package:nutriguide/features/reminders/domain/reminders.dart';

import '../../support/plan_samples.dart';
import '../../support/pump_screen.dart';

class _FakeRamadanApi extends RamadanApi {
  _FakeRamadanApi({this.fail = false, this.server = false}) : super(Dio());

  final bool fail;
  bool server;
  final sent = <bool>[];

  @override
  Future<bool> set({required bool enabled}) async {
    if (fail) {
      throw StateError('offline');
    }
    sent.add(enabled);
    server = enabled;
    return enabled;
  }

  @override
  Future<bool> current() async => server;
}

Future<ProviderContainer> _pump(
  WidgetTester tester,
  _FakeRamadanApi api, {
  Map<String, Object> preferences = const <String, Object>{},
}) async {
  await pumpScreen(
    tester,
    const RamadanScreen(),
    preferences: preferences,
    overrides: [ramadanApiProvider.overrideWithValue(api)],
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(
    tester.element(find.byKey(const Key('ramadan-screen'))),
  );
}

void main() {
  group('Ramadan times', () {
    const settings = RamadanSettings(
      enabled: true,
      suhoorMinutes: 4 * 60 + 30,
      iftarMinutes: 18 * 60,
    );

    test('meals start at suhoor, iftar, and the snack after iftar', () {
      expect(ramadanMealStarts(settings), <String, int>{
        'BREAKFAST': 270,
        'DINNER': 1080,
        'SNACK': 1230,
      });
    });

    test('water reminders stay between iftar and suhoor, across midnight', () {
      final times = ramadanWaterMinutes(settings);
      expect(times, <int>[1110, 1200, 1290, 1380, 30, 120, 210]);
      // 18:30 .. 03:30: none during the fasting hours.
      for (final minute in times) {
        expect(minute >= 1080 || minute < 270, isTrue);
      }
      const short = RamadanSettings(
        suhoorMinutes: 3 * 60,
        iftarMinutes: 20 * 60,
      );
      expect(ramadanWaterMinutes(short), <int>[1230, 1320, 1410, 60, 150]);
    });

    test('windows use the device times and the plan date', () {
      final windows = ramadanWindows('2027-02-10', settings);
      expect(
        [for (final w in windows) '${w.slot} ${w.start}-${w.end}'],
        <String>[
          'BREAKFAST 04:30-05:00',
          'DINNER 18:00-19:00',
          'SNACK 20:30-21:00',
        ],
      );
      expect(windows.every((w) => w.date == '2027-02-10'), isTrue);
    });

    test('planReminders schedules the given water times', () {
      final specs = planReminders(
        const ReminderSettings(water: true, meals: true),
        mealStarts: ramadanMealStarts(settings),
        hasWaterGoal: true,
        waterMinutes: ramadanWaterMinutes(settings),
      );
      final water = specs.where((s) => s.kind == ReminderKind.water).toList();
      expect(water, hasLength(7));
      expect((water.first.hour, water.first.minute), (18, 30));
      expect((water.last.hour, water.last.minute), (3, 30));
      final meals = specs.where((s) => s.kind == ReminderKind.meals).toList();
      expect(
        [for (final m in meals) m.slot],
        <String>['BREAKFAST', 'DINNER', 'SNACK'],
      );
    });
  });

  test(
    'a plan without a lunch is a Ramadan plan and gets the Ramadan names',
    () {
      final ramadan = sampleDay(
        planDate: '2027-02-10',
        items: [
          sampleItem(slot: 'BREAKFAST'),
          sampleItem(planItemId: 2, slot: 'DINNER'),
          sampleItem(planItemId: 3, slot: 'SNACK'),
        ],
      );
      final regular = sampleDay(
        planDate: '2027-02-10',
        items: [
          sampleItem(slot: 'BREAKFAST'),
          sampleItem(planItemId: 2, slot: 'LUNCH'),
          sampleItem(planItemId: 3, slot: 'DINNER'),
        ],
      );
      expect(ramadan.isRamadan, isTrue);
      expect(regular.isRamadan, isFalse);
      final l10n = AppLocalizationsAr();
      expect(slotLabel(l10n, 'BREAKFAST', ramadan: true), 'السحور');
      expect(slotLabel(l10n, 'DINNER', ramadan: true), 'الإفطار');
      expect(slotLabel(l10n, 'SNACK', ramadan: true), slotLabel(l10n, 'SNACK'));
      expect(slotLabel(l10n, 'BREAKFAST'), isNot('السحور'));
    },
  );

  testWidgets('the switch saves on the server and is remembered', (
    WidgetTester tester,
  ) async {
    final api = _FakeRamadanApi();
    final container = await _pump(tester, api);
    expect(container.read(ramadanProvider).enabled, isFalse);

    await tester.tap(find.byKey(const Key('ramadan-switch')));
    await tester.pumpAndSettle();

    expect(api.sent, <bool>[true]);
    expect(container.read(ramadanProvider).enabled, isTrue);
    expect(
      find.text('تعذّر حفظ وضع رمضان. تحقّق من الاتصال وحاول مجددًا.'),
      findsNothing,
    );
  });

  testWidgets('a failed save says so and keeps the switch off', (
    WidgetTester tester,
  ) async {
    final api = _FakeRamadanApi(fail: true);
    final container = await _pump(tester, api);

    await tester.tap(find.byKey(const Key('ramadan-switch')));
    await tester.pumpAndSettle();

    expect(container.read(ramadanProvider).enabled, isFalse);
    expect(
      find.text('تعذّر حفظ وضع رمضان. تحقّق من الاتصال وحاول مجددًا.'),
      findsOneWidget,
    );
  });

  testWidgets('the server flag wins over the cached one', (
    WidgetTester tester,
  ) async {
    final api = _FakeRamadanApi(server: true);
    final container = await _pump(tester, api);
    expect(container.read(ramadanProvider).enabled, isTrue);
  });

  testWidgets('the diabetes warning shows only with diabetes', (
    WidgetTester tester,
  ) async {
    final container = await _pump(tester, _FakeRamadanApi());
    expect(find.byKey(const Key('ramadan-diabetes')), findsNothing);

    container
        .read(userContextProvider.notifier)
        .replace(
          const CachedUser(
            eligible: true,
            goalType: 'MAINTAIN',
            conditions: <String>['DIABETES_T2'],
            allergenCodes: <String>[],
            hasDislike: false,
          ),
        );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('ramadan-diabetes')), findsOneWidget);
    expect(find.textContaining('70'), findsOneWidget);
  });
}
