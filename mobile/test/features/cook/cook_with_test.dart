import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutriguide/features/cook/data/cook_with_api.dart';
import 'package:nutriguide/features/cook/domain/cook_with.dart';
import 'package:nutriguide/features/cook/presentation/cook_with_screen.dart';
import 'package:nutriguide/features/plan/data/plan_providers.dart';

import '../../support/plan_samples.dart';
import '../../support/pump_screen.dart';

class _FakeCookApi extends CookWithApi {
  _FakeCookApi() : super(Dio());

  final sent = <List<int>>[];

  @override
  Future<List<CookIngredient>> search(String query) async => <CookIngredient>[
    CookIngredient(id: query.length, name: query),
  ];

  @override
  Future<CookWithResult> find(List<int> ingredientIds) async {
    sent.add(ingredientIds);
    return const CookWithResult(
      remainingKcal: 820,
      matches: <CookMatch>[
        CookMatch(
          mealId: 7,
          name: 'شكشوكة',
          kcal: 410,
          haveCount: 2,
          totalCount: 3,
          missing: <String>['فلفل أخضر'],
          slots: <String>['BREAKFAST'],
        ),
      ],
    );
  }
}

void main() {
  test('the swap target is the first unlogged item in an allowed slot', () {
    final items = <({int planItemId, String slot, bool logged})>[
      (planItemId: 1, slot: 'BREAKFAST', logged: true),
      (planItemId: 2, slot: 'LUNCH', logged: false),
      (planItemId: 3, slot: 'DINNER', logged: false),
    ];
    expect(swapTarget(items, <String>['BREAKFAST']), isNull);
    expect(swapTarget(items, <String>['DINNER', 'LUNCH']), 3);
    expect(swapTarget(items, <String>['BREAKFAST', 'LUNCH']), 2);
  });

  testWidgets(
    'common chips add ingredients and the results show what is missing',
    (WidgetTester tester) async {
      final api = _FakeCookApi();
      await pumpScreen(
        tester,
        const CookWithScreen(),
        logicalSize: const Size(320, 640),
        overrides: [
          cookWithApiProvider.overrideWithValue(api),
          todayPlanProvider.overrideWith(
            (ref) => Stream.value(
              sampleDay(
                planDate: '2026-11-20',
                items: [sampleItem(slot: 'LUNCH')],
              ),
            ),
          ),
        ],
      );
      await tester.pumpAndSettle();
      final find0 = tester.widget<FilledButton>(
        find.byKey(const Key('cook-find')),
      );
      expect(find0.onPressed, isNull);

      await tester.tap(find.byKey(const Key('cook-common-بيض')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('cook-common-طماطم')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('cook-selected-3')), findsOneWidget);
      expect(find.byKey(const Key('cook-selected-5')), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('cook-find')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('cook-find')));
      await tester.pumpAndSettle();
      expect(api.sent, <List<int>>[
        <int>[3, 5],
      ]);
      await tester.scrollUntilVisible(
        find.byKey(const Key('cook-add-7')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('ينقصك: فلفل أخضر'), findsOneWidget);
      expect(find.text('لديك 2 من 3'), findsOneWidget);

      // Today's plan has no breakfast to replace.
      await tester.ensureVisible(find.byKey(const Key('cook-add-7')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('cook-add-7')));
      await tester.pumpAndSettle();
      expect(
        find.text('لا توجد في خطة اليوم وجبة مناسبة لاستبدالها.'),
        findsOneWidget,
      );
    },
  );
}
