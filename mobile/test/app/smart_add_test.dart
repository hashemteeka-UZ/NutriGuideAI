import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutriguide/app/smart_add.dart';

import '../support/pump_app.dart';
import '../support/pump_screen.dart';

void main() {
  Widget host() {
    return Scaffold(
      body: Builder(
        builder: (BuildContext context) => Center(
          child: SmartAddButton(
            onTap: () => unawaited(showSmartAddSheet(context)),
            onLongPress: () => unawaited(showSmartAddSheet(context)),
          ),
        ),
      ),
    );
  }

  testNutriguide('the sheet lists five ways; later phases are marked soon', (
    tester,
  ) async {
    await pumpScreen(tester, host());
    expect(find.text('إضافة ذكية'), findsOneWidget);
    await tester.tap(find.byKey(const Key('smart-add')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('smart-add-sheet')), findsOneWidget);
    for (final key in <String>[
      'smart-photo',
      'smart-scan',
      'smart-voice',
      'smart-ask',
      'smart-reading',
    ]) {
      expect(find.byKey(Key(key)), findsOneWidget);
    }
    expect(find.text('صوّر طبقك'), findsOneWidget);
    expect(find.text('قريبًا'), findsNWidgets(3));
    // A soon tile does nothing.
    await tester.tap(find.byKey(const Key('smart-voice')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('smart-add-sheet')), findsOneWidget);

    await tester.tap(find.byKey(const Key('smart-reading')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('smart-add-sheet')), findsNothing);
    expect(find.byKey(const Key('reading-sheet')), findsOneWidget);
  });

  testNutriguide('scan opens the scanner; a long press opens the sheet', (
    tester,
  ) async {
    await pumpScreen(tester, host());
    await tester.longPress(find.byKey(const Key('smart-add')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('smart-add-sheet')), findsOneWidget);
    await tester.tap(find.byKey(const Key('smart-scan')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('camera-rationale')), findsOneWidget);
  });
}
