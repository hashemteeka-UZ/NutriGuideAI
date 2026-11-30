// Accessibility checks: Android 48 dp targets (also WCAG 2.2 SC 2.5.8) and
// labelled tap targets, on the four main tabs with large text.
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutriguide/core/db/app_database.dart' hide PlanItem;
import 'package:nutriguide/features/auth/domain/account_info.dart';
import 'package:nutriguide/features/auth/domain/session.dart';
import 'package:nutriguide/features/plan/data/plan_providers.dart';

import '../support/fake_auth_repository.dart';
import '../support/pump_app.dart';

void main() {
  final clock = DateTime(2026, 10, 24, 10, 30);
  Future<AppDatabase> seeded() async {
    final database = AppDatabase(NativeDatabase.memory());
    final now = DateTime.utc(2026, 10, 24);
    await database
        .into(database.plans)
        .insert(
          PlansCompanion.insert(
            planDate: '2026-10-24',
            planId: 1,
            algorithmVersion: 'cp-sat',
            createdAt: now,
            kcal: 1800,
            proteinG: 90,
            carbG: 180,
            fatG: 60,
            fiberG: 30,
            totalsKcal: const Value(1750),
            kcalWithin10pct: true,
            fetchedAt: now,
          ),
        );
    await database
        .into(database.plans)
        .insert(
          PlansCompanion.insert(
            planDate: '2026-10-25',
            planId: 2,
            algorithmVersion: 'cp-sat',
            createdAt: now,
            kcal: 1800,
            proteinG: 90,
            carbG: 180,
            fatG: 60,
            fiberG: 30,
            totalsKcal: const Value(1600),
            kcalWithin10pct: false,
            fetchedAt: now,
          ),
        );
    await database
        .into(database.planItems)
        .insert(
          PlanItemsCompanion.insert(
            planItemId: const Value(1),
            planDate: '2026-10-24',
            position: 0,
            slot: 'BREAKFAST',
            mealId: 10,
            mealName: 'فول',
            servingsMultiplier: 1,
            grams: 250,
            kcal: 400,
            proteinG: 20,
            carbG: 30,
            fatG: 10,
            reasonCodes: '["HIGH_PROTEIN","FITS_KCAL_TARGET"]',
            wasSwapped: false,
            logged: false,
          ),
        );
    await database
        .into(database.planItems)
        .insert(
          PlanItemsCompanion.insert(
            planItemId: const Value(2),
            planDate: '2026-10-25',
            position: 0,
            slot: 'LUNCH',
            mealId: 11,
            mealName: 'عدس',
            servingsMultiplier: 1,
            grams: 300,
            kcal: 500,
            proteinG: 25,
            carbG: 40,
            fatG: 12,
            reasonCodes: '[]',
            wasSwapped: false,
            logged: false,
          ),
        );
    await database
        .into(database.mealWindows)
        .insert(
          MealWindowsCompanion.insert(
            windowDate: '2026-10-24',
            slot: 'BREAKFAST',
            start: '08:00',
            end: '12:00',
          ),
        );
    await database
        .into(database.daySummaries)
        .insert(
          DaySummariesCompanion.insert(
            summaryDate: '2026-10-24',
            planItemsTotal: 1,
            planItemsConsumed: 0,
            totalMl: 0,
            goalMl: const Value(2000),
            requiresClinician: false,
            fetchedAt: now,
          ),
        );
    await database
        .into(database.meals)
        .insert(
          MealsCompanion.insert(
            lang: 'ar',
            mealId: 10,
            name: 'فول',
            searchKey: 'فول',
            servingGrams: 250,
            servings: 1,
            totalGrams: 250,
            kcal: 400,
            proteinG: 20,
            carbG: 30,
            fatG: 10,
            source: 'test',
            datasetVersion: 'v',
          ),
        );
    return database;
  }

  testNutriguide(
    'main tabs meet the tap target and label guidelines at 130 % text',
    (tester) async {
      final database = await seeded();
      addTearDown(database.close);
      await pumpNutriguide(
        tester,
        auth: FakeAuthRepository(
          restored: const SignedIn(
            account: AccountInfo(hasProfile: true, email: 'a@b.co'),
          ),
        ),
        database: database,
        logicalSize: const Size(393, 852),
        textScale: 1.3,
        extra: [planClockProvider.overrideWithValue(() => clock)],
      );
      final handle = tester.ensureSemantics();
      for (final tab in <String>['today', 'plan', 'progress', 'me']) {
        if (tab != 'today') {
          await tester.tap(find.byKey(Key('tab-$tab')));
          await tester.pumpAndSettle();
        }
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        expect(tester.takeException(), isNull, reason: tab);
      }
      handle.dispose();
    },
  );
}
