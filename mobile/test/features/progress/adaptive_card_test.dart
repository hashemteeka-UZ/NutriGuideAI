import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutriguide/core/api/generated/models/adaptive_suggestion_view.dart';
import 'package:nutriguide/core/theme/app_theme.dart';
import 'package:nutriguide/features/plan/data/plan_providers.dart';
import 'package:nutriguide/features/progress/data/adaptive_api.dart';
import 'package:nutriguide/features/progress/domain/adaptive.dart';
import 'package:nutriguide/features/progress/presentation/adaptive_card.dart';

import '../../support/pump_screen.dart';

AdaptiveView _view({
  AdaptiveStatus status = AdaptiveStatus.suggest,
  int? proposed = 2214,
}) {
  return AdaptiveView(
    status: status,
    windowDays: 28,
    loggedDays: status == AdaptiveStatus.insufficientData ? 9 : 24,
    weights: status == AdaptiveStatus.insufficientData ? 2 : 4,
    trend: <AdaptiveTrendPoint>[
      for (var day = 0; day < 28; day++)
        AdaptiveTrendPoint(
          day: DateTime(2026, 11, 2 + day),
          trendKg: 90 - day * 0.01,
          weightKg: day % 9 == 0 ? 90 - day * 0.02 : null,
        ),
    ],
    currentTdeeKcal: 2914,
    currentTargetKcal: 2364,
    meanIntakeKcal: 2600,
    weightChangeKg: 0,
    estimatedTdeeKcal: 2600,
    proposedTargetKcal: status == AdaptiveStatus.suggest ? proposed : null,
    changeKcal: status == AdaptiveStatus.suggest ? -150 : null,
    nextPossibleOn: status == AdaptiveStatus.cooldown
        ? DateTime(2026, 12, 7)
        : null,
  );
}

class _FakeAdaptiveApi extends AdaptiveApi {
  _FakeAdaptiveApi({this.fail = false}) : super(Dio());

  final bool fail;
  var accepted = 0;

  @override
  Future<AdaptiveView> suggestion() async => _view();

  @override
  Future<void> accept() async {
    if (fail) {
      throw StateError('offline');
    }
    accepted += 1;
  }
}

Future<void> _pump(
  WidgetTester tester,
  AdaptiveView? view, {
  _FakeAdaptiveApi? api,
  Locale locale = const Locale('ar'),
  ThemeData? theme,
  Size size = const Size(400, 900),
  void Function()? onRefresh,
}) {
  return pumpScreen(
    tester,
    const Scaffold(body: SingleChildScrollView(child: AdaptiveCard())),
    locale: locale,
    theme: theme,
    logicalSize: size,
    overrides: [
      adaptiveSuggestionProvider.overrideWith((ref) async => view),
      adaptiveApiProvider.overrideWithValue(api ?? _FakeAdaptiveApi()),
      userContextRefreshProvider.overrideWithValue(() async {
        onRefresh?.call();
      }),
    ],
  );
}

void main() {
  testWidgets('a suggestion explains the reason and shows both buttons', (
    WidgetTester tester,
  ) async {
    await _pump(tester, _view());

    expect(find.byKey(const Key('adaptive-trend')), findsOneWidget);
    final message = tester.widget<Text>(
      find.byKey(const Key('adaptive-message')),
    );
    expect(message.data, startsWith('متوسط ما سجّلته 2,600 سعرة'));
    expect(message.data, contains('بدل 2,914'));
    final proposal = tester.widget<Text>(
      find.byKey(const Key('adaptive-proposal')),
    );
    expect(proposal.data, contains('2,364'));
    expect(proposal.data, contains('2,214'));
    expect(find.text('اعتمد الهدف الجديد'), findsOneWidget);
    expect(find.text('ليس الآن'), findsOneWidget);
  });

  testWidgets('accept calls the server once and reloads the target', (
    WidgetTester tester,
  ) async {
    final api = _FakeAdaptiveApi();
    var refreshed = 0;
    await _pump(tester, _view(), api: api, onRefresh: () => refreshed += 1);

    await tester.tap(find.byKey(const Key('adaptive-accept')));
    await tester.pumpAndSettle();

    expect(api.accepted, 1);
    expect(refreshed, 1);
    expect(find.text('تم تحديث هدفك اليومي'), findsOneWidget);
  });

  testWidgets('a failed accept says so and changes nothing', (
    WidgetTester tester,
  ) async {
    final api = _FakeAdaptiveApi(fail: true);
    await _pump(tester, _view(), api: api);

    await tester.tap(find.byKey(const Key('adaptive-accept')));
    await tester.pumpAndSettle();

    expect(api.accepted, 0);
    expect(find.text('تعذّر تحديث الهدف، حاول لاحقًا'), findsOneWidget);
  });

  testWidgets('not now hides the card without calling the server', (
    WidgetTester tester,
  ) async {
    final api = _FakeAdaptiveApi();
    await _pump(tester, _view(), api: api);

    await tester.tap(find.byKey(const Key('adaptive-later')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('adaptive-card')), findsNothing);
    expect(api.accepted, 0);
  });

  testWidgets('insufficient data lists what is missing and has no buttons', (
    WidgetTester tester,
  ) async {
    await _pump(tester, _view(status: AdaptiveStatus.insufficientData));

    final message = tester.widget<Text>(
      find.byKey(const Key('adaptive-message')),
    );
    expect(message.data, contains('14'));
    expect(message.data, contains('70%'));
    expect(message.data, contains('حتى الآن: 9 يومًا'));
    expect(find.byKey(const Key('adaptive-accept')), findsNothing);
  });

  testWidgets('cooldown names the next check date', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      _view(status: AdaptiveStatus.cooldown),
      locale: const Locale('en'),
    );

    final message = tester.widget<Text>(
      find.byKey(const Key('adaptive-message')),
    );
    expect(message.data, contains('check again on'));
    expect(find.byKey(const Key('adaptive-accept')), findsNothing);
  });

  testWidgets('offline (null) shows nothing', (WidgetTester tester) async {
    await _pump(tester, null);
    expect(find.byKey(const Key('adaptive-card')), findsNothing);
  });

  for (final (name, locale, theme) in <(String, Locale, ThemeData)>[
    ('Arabic light', const Locale('ar'), AppTheme.light()),
    ('Arabic dark', const Locale('ar'), AppTheme.dark()),
    ('English dark', const Locale('en'), AppTheme.dark()),
  ]) {
    testWidgets('fits 320x640 without overflow: $name', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        _view(),
        locale: locale,
        theme: theme,
        size: const Size(320, 640),
      );
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('adaptive-accept')), findsOneWidget);
    });
  }

  test('the generated view maps every status', () {
    for (final status in <String>[
      'INSUFFICIENT_DATA',
      'UNRELIABLE',
      'NO_CHANGE',
      'COOLDOWN',
      'AT_LIMIT',
      'SUGGEST',
    ]) {
      final view = adaptiveView(
        AdaptiveSuggestionView.fromJson(<String, Object?>{
          'status': status,
          'date_from': '2026-11-02',
          'date_to': '2026-11-29',
          'window_days': 28,
          'logged_days': 24,
          'weights': 4,
          'trend': <Object?>[
            <String, Object?>{
              'day': '2026-11-02',
              'weight_kg': 90,
              'trend_kg': 90,
            },
          ],
          'current_tdee_kcal': 2914,
          'current_target_kcal': 2364,
          'proposed_target_kcal': status == 'SUGGEST' ? 2214 : null,
        }),
      );
      expect(view.canAccept, status == 'SUGGEST');
      expect(view.trend.single.weightKg, 90);
    }
  });
}
