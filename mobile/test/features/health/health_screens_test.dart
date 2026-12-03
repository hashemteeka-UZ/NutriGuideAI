import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutriguide/core/db/app_database.dart' hide HealthReading;
import 'package:nutriguide/core/sync/outbox_store.dart';
import 'package:nutriguide/features/health/data/health_providers.dart';
import 'package:nutriguide/features/health/data/health_repository.dart';
import 'package:nutriguide/features/health/domain/reading.dart';
import 'package:nutriguide/features/health/presentation/readings_chart.dart';
import 'package:nutriguide/features/health/presentation/readings_screen.dart';
import 'package:nutriguide/features/plan/data/user_context.dart';
import 'package:nutriguide/features/plan/domain/cached_user.dart';
import 'package:nutriguide/features/profile/presentation/widgets/wheel_picker.dart';

import '../../support/pump_app.dart';
import '../../support/pump_screen.dart';

void main() {
  Future<AppDatabase> seeded(List<ReadingDraft> drafts) async {
    final database = AppDatabase(NativeDatabase.memory());
    final repository = HealthRepository(
      database,
      OutboxStore(database),
      OfflineHealthApi(),
      now: () => screenNow,
    );
    for (final draft in drafts) {
      await repository.add(draft);
    }
    return database;
  }

  Future<void> setWheel(WidgetTester tester, String key, int value) async {
    tester
        .widget<NumberWheel>(
          find.descendant(
            of: find.byKey(Key(key)),
            matching: find.byType(NumberWheel),
          ),
        )
        .onChanged(value.toDouble());
    await tester.pumpAndSettle();
  }

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testNutriguide('empty list, then a crisis reading is saved with the banner', (
    tester,
  ) async {
    final database = await pumpScreen(tester, const ReadingsScreen());
    expect(find.byKey(const Key('readings-empty')), findsOneWidget);
    expect(find.text('لا توجد قراءات ضغط بعد'), findsOneWidget);
    // Offline: the insights card says why it has nothing yet.
    expect(find.text('تظهر الملاحظة عند الاتصال بالإنترنت'), findsOneWidget);

    await tester.tap(find.byKey(const Key('readings-add')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reading-sheet')), findsOneWidget);
    // 115/75 by default: normal, no banner.
    expect(find.text('طبيعي'), findsOneWidget);
    expect(find.byKey(const Key('urgent-banner')), findsNothing);

    await setWheel(tester, 'wheel-systolic', 185);
    expect(find.text('مرتفع جدًا'), findsOneWidget);
    expect(find.byKey(const Key('urgent-banner')), findsOneWidget);
    expect(
      find.text('راجع طبيبك أو اتصل بالإسعاف 191 إذا شعرت بأعراض'),
      findsOneWidget,
    );

    await tapVisible(tester, find.byKey(const Key('reading-save')));
    expect(find.byKey(const Key('reading-sheet')), findsNothing);
    final row = await database.select(database.healthReadings).getSingle();
    expect(row.systolic, 185);
    expect(row.category, 'BP_CRISIS');
    expect(row.urgent, isTrue);
    expect(find.byKey(Key('reading-${row.clientUuid}')), findsOneWidget);
    expect(find.text('185/75'), findsOneWidget);
    expect(find.byKey(const Key('urgent-banner')), findsOneWidget);
    final op = (await OutboxStore(database).pending(10)).single;
    expect(op.opType, 'READING_CREATE');
  });

  testNutriguide('glucose: context chips change the verdict', (tester) async {
    final database = await pumpScreen(
      tester,
      const ReadingsScreen(initialKind: ReadingKind.glucose),
    );
    expect(find.text('لا توجد قراءات سكر بعد'), findsOneWidget);
    await tester.tap(find.byKey(const Key('readings-add')));
    await tester.pumpAndSettle();
    await setWheel(tester, 'wheel-glucose', 150);
    // Fasting: above the 80-130 target.
    expect(find.text('أعلى من الهدف'), findsOneWidget);
    await tester.tap(find.byKey(const Key('ctx-AFTER_MEAL_2H')));
    await tester.pumpAndSettle();
    expect(find.text('ضمن الهدف'), findsOneWidget);
    await tapVisible(tester, find.byKey(const Key('reading-save')));
    final row = await database.select(database.healthReadings).getSingle();
    expect(row.kind, 'GLUCOSE');
    expect(row.glucoseContext, 'AFTER_MEAL_2H');
    expect(row.category, 'GLUCOSE_IN_TARGET');
  });

  testNutriguide('a tapped reading can be deleted', (tester) async {
    final database = await seeded(<ReadingDraft>[
      ReadingDraft.bloodPressure(
        systolic: 128,
        diastolic: 82,
        pulse: 70,
        measuredAt: screenNow.subtract(const Duration(hours: 2)),
      ),
    ]);
    addTearDown(database.close);
    await pumpScreen(tester, const ReadingsScreen(), database: database);
    expect(find.text('128/82'), findsOneWidget);
    expect(find.textContaining('70'), findsWidgets);
    await tester.tap(find.text('128/82'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reading-delete')), findsOneWidget);
    // Editing hides the kind switch.
    expect(find.byKey(const Key('reading-kind')), findsNothing);
    await tapVisible(tester, find.byKey(const Key('reading-delete')));
    expect(find.byKey(const Key('readings-empty')), findsOneWidget);
    expect(await database.select(database.healthReadings).get(), isEmpty);
  });

  testNutriguide('insights show the observation with its counts', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      const ReadingsScreen(),
      healthApi: FixedHealthApi(
        const ReadingInsights(
          days: 30,
          bloodPressure: SodiumPressure(
            sodiumLimitMg: 2000,
            overMean: 136.4,
            overN: 6,
            withinMean: 127.5,
            withinN: 8,
          ),
        ),
      ),
    );
    final card = find.byKey(const Key('insights-card'));
    expect(
      find.descendant(of: card, matching: find.textContaining('136.4')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: card,
        matching: find.textContaining('عدد القراءات 6 و8'),
      ),
      findsOneWidget,
    );
    // The glucose side has nothing yet.
    await tester.tap(find.text('السكر'));
    await tester.pumpAndSettle();
    expect(find.text('سجّل قراءات أكثر لنعطيك ملاحظة'), findsOneWidget);
  });

  testNutriguide('the chart draws a week and a month', (tester) async {
    final database = await seeded(<ReadingDraft>[
      for (var day = 0; day < 5; day++)
        ReadingDraft.bloodPressure(
          systolic: 125 + day * 3,
          diastolic: 80,
          measuredAt: screenNow.subtract(Duration(days: day, hours: 1)),
        ),
    ]);
    addTearDown(database.close);
    await pumpScreen(tester, const ReadingsChartScreen(), database: database);
    expect(find.byKey(const Key('readings-chart-paint')), findsOneWidget);
    expect(find.text('النطاق المستهدف'), findsOneWidget);
    expect(find.text('5 أيام فيها قراءات من 7'), findsOneWidget);
    await tester.tap(find.text('شهر'));
    await tester.pumpAndSettle();
    expect(find.text('5 أيام فيها قراءات من 30'), findsOneWidget);
    await tester.tap(find.text('السكر').first);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('chart-empty')), findsOneWidget);
  });

  testNutriguide('the latest reading card shows the newest value', (
    tester,
  ) async {
    final database = await seeded(<ReadingDraft>[
      ReadingDraft.glucose(
        glucoseMgdl: 104,
        glucoseContext: GlucoseContext.fasting,
        measuredAt: screenNow.subtract(const Duration(hours: 1)),
      ),
      ReadingDraft.bloodPressure(
        systolic: 119,
        diastolic: 77,
        measuredAt: screenNow.subtract(const Duration(days: 1)),
      ),
    ]);
    addTearDown(database.close);
    var opened = 0;
    await pumpScreen(
      tester,
      Scaffold(body: LatestReadingCard(onOpen: () => opened += 1)),
      database: database,
    );
    expect(find.text('104'), findsOneWidget);
    expect(find.text('ضمن الهدف'), findsOneWidget);
    await tester.tap(find.byKey(const Key('latest-reading-card')));
    expect(opened, 1);
  });

  test('Today shows the readings card for a condition or any reading', () {
    ProviderContainer container({
      List<String> conditions = const <String>[],
      HealthReading? latest,
    }) {
      final c = ProviderContainer(
        overrides: [latestReadingProvider.overrideWithValue(AsyncData(latest))],
      );
      addTearDown(c.dispose);
      c
          .read(userContextProvider.notifier)
          .replace(
            CachedUser(
              eligible: true,
              goalType: 'MAINTAIN',
              conditions: conditions,
              allergenCodes: const <String>[],
              hasDislike: false,
            ),
          );
      return c;
    }

    expect(container().read(showReadingsCardProvider), isFalse);
    expect(
      container(conditions: <String>['HYPERTENSION'])
          .read(showReadingsCardProvider),
      isTrue,
    );
    expect(
      container(conditions: <String>['DIABETES_INSULIN'])
          .read(showReadingsCardProvider),
      isTrue,
    );
    expect(
      container(conditions: <String>['CKD']).read(showReadingsCardProvider),
      isFalse,
    );
    expect(
      container(
        latest: HealthReading(
          clientUuid: 'a',
          kind: ReadingKind.glucose,
          measuredAt: screenNow,
          category: ReadingCategory.glucoseInTarget,
          urgent: false,
          pending: false,
          rejected: false,
          glucoseMgdl: 100,
        ),
      ).read(showReadingsCardProvider),
      isTrue,
    );
  });
}
