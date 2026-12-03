import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutriguide/core/ui/kit.dart';

Widget _app({required bool reduce}) {
  return MediaQuery(
    data: MediaQueryData(disableAnimations: reduce),
    child: const Directionality(
      textDirection: TextDirection.rtl,
      child: Center(
        child: PressScale(
          child: SizedBox(
            key: Key('box'),
            width: 100,
            height: 100,
            child: ColoredBox(color: Color(0xFF00AA00)),
          ),
        ),
      ),
    ),
  );
}

double _scale(WidgetTester tester) {
  return tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;
}

void main() {
  testWidgets('a pressed surface settles and springs back', (tester) async {
    await tester.pumpWidget(_app(reduce: false));
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('box'))),
    );
    await tester.pump();
    expect(_scale(tester), 0.97);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(_scale(tester), 1);
  });

  testWidgets('a drag releases the press', (tester) async {
    await tester.pumpWidget(_app(reduce: false));
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('box'))),
    );
    await tester.pump();
    await gesture.moveBy(const Offset(0, 30));
    await tester.pump();
    expect(_scale(tester), 1);
    await gesture.up();
  });

  testWidgets('no motion with reduced motion', (tester) async {
    await tester.pumpWidget(_app(reduce: true));
    expect(find.byType(AnimatedScale), findsNothing);
  });
}
