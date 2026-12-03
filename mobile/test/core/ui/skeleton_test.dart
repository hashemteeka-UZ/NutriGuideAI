import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutriguide/core/theme/app_theme.dart';
import 'package:nutriguide/core/ui/skeleton.dart';

Widget _app({required bool reduce}) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: reduce),
      child: const Scaffold(body: SkeletonList(count: 3)),
    ),
  );
}

void main() {
  testWidgets('the placeholder keeps the list shape and sweeps', (
    tester,
  ) async {
    await tester.pumpWidget(_app(reduce: false));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byKey(const Key('skeleton-list')), findsOneWidget);
    expect(find.byType(SkeletonBlock), findsNWidgets(9));
    expect(tester.binding.hasScheduledFrame, isTrue);
  });

  testWidgets('with reduced motion it stays still', (tester) async {
    await tester.pumpWidget(_app(reduce: true));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('skeleton-list')), findsOneWidget);
  });
}
