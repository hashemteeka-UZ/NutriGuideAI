import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutriguide/core/db/app_database.dart';
import 'package:nutriguide/core/sync/outbox_store.dart';
import 'package:nutriguide/features/products/data/products_repository.dart';
import 'package:nutriguide/features/products/domain/product.dart';
import 'package:nutriguide/features/products/presentation/product_sheet.dart';
import 'package:nutriguide/features/products/presentation/scan_camera.dart';
import 'package:nutriguide/features/products/presentation/scan_history_screen.dart';
import 'package:nutriguide/features/products/presentation/scanner_screen.dart';

import '../../support/pump_app.dart';
import '../../support/pump_screen.dart';

void main() {
  final found = FakeProductsApi(
    products: const <String, Product>{sampleBarcode: sampleProduct},
  );

  /// A page with one button that opens the sheet for [barcode].
  Widget opener(String barcode) {
    return Scaffold(
      body: Builder(
        builder: (BuildContext context) => Center(
          child: TextButton(
            key: const Key('open'),
            onPressed: () =>
                unawaited(showProductSheet(context, barcode: barcode)),
            child: const Text('open'),
          ),
        ),
      ),
    );
  }

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testNutriguide('a found product shows its grade, lights and portion', (
    tester,
  ) async {
    final database = await pumpScreen(
      tester,
      opener(sampleBarcode),
      productsApi: found,
    );
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('product-name')), findsOneWidget);
    expect(find.text('عصير برتقال'), findsOneWidget);
    expect(find.byKey(const Key('grade-C')), findsOneWidget);
    expect(
      find.text('يوجد عنصر مرتفع، لذا الدرجة لا تتجاوز ج'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('product-allergens')), findsOneWidget);
    expect(find.byKey(const Key('light-sugars')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('light-sugars')),
        matching: find.textContaining('مرتفع'),
      ),
      findsOneWidget,
    );
    // One 250 ml serving by default.
    expect(
      find.descendant(
        of: find.byKey(const Key('fact-kcal')),
        matching: find.text('110'),
      ),
      findsOneWidget,
    );
    await tapVisible(tester, find.byKey(const Key('portion-plus')));
    expect(
      find.descendant(
        of: find.byKey(const Key('fact-kcal')),
        matching: find.text('165'),
      ),
      findsOneWidget,
    );

    await tapVisible(tester, find.byKey(const Key('product-add-log')));
    expect(find.byKey(const Key('product-sheet')), findsNothing);
    expect(find.text('أُضيف إلى سجلك'), findsOneWidget);
    final row = await database.select(database.consumptionLogs).getSingle();
    expect(row.kind, 'DISH');
    final scans = await database.select(database.scannedProducts).get();
    expect(scans.single.grade, 'C');
  });

  testNutriguide('not found: the label form adds the product', (tester) async {
    final api = FakeProductsApi();
    await pumpScreen(tester, opener(sampleBarcode), productsApi: api);
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('product-not-found')), findsOneWidget);
    expect(find.text('لم نجد هذا المنتج'), findsOneWidget);
    final photo = tester.widget<ButtonStyleButton>(
      find.byKey(const Key('product-photo-label')),
    );
    expect(photo.onPressed, isNotNull);

    await tapVisible(tester, find.byKey(const Key('product-manual')));
    expect(find.byKey(const Key('label-form')), findsOneWidget);
    await tester.tap(find.byKey(const Key('label-save')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('label-error')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('label-name')), 'لبنة');
    await tester.enterText(find.byKey(const Key('label-kcal')), '160');
    await tester.enterText(find.byKey(const Key('label-sugars')), '3,5');
    await tapVisible(tester, find.byKey(const Key('label-save')));
    expect(api.labels.single.kcal, 160);
    expect(api.labels.single.sugarsG, 3.5);
    expect(find.byKey(const Key('label-form')), findsNothing);
    // The sheet comes back with the saved product.
    expect(find.text('لبنة'), findsOneWidget);
    expect(find.byKey(const Key('product-body')), findsOneWidget);
  });

  testNutriguide('offline lookups say so and offer a retry', (tester) async {
    await pumpScreen(
      tester,
      opener(sampleBarcode),
      productsApi: FakeProductsApi(error: 'NETWORK'),
    );
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('product-problem-NETWORK')), findsOneWidget);
    expect(
      find.text('لا يوجد اتصال. البحث عن المنتجات يحتاج الإنترنت.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('product-retry')), findsOneWidget);
  });

  testNutriguide('the scanner asks first, then opens the sheet once per code', (
    tester,
  ) async {
    final camera = _FakeCamera();
    await pumpScreen(
      tester,
      const ScannerScreen(),
      productsApi: found,
      overrides: [scanCameraProvider.overrideWithValue(camera)],
    );
    expect(find.byKey(const Key('camera-rationale')), findsOneWidget);
    await tester.tap(find.byKey(const Key('camera-continue')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('scanner-screen')), findsOneWidget);
    expect(find.byKey(const Key('scan-frame')), findsOneWidget);

    await tester.tap(find.byKey(const Key('scanner-torch')));
    await tester.pump();
    expect(camera.torch!.value, isTrue);

    camera.onCode!('4006381333932');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('product-sheet')), findsNothing);

    camera.onCode!(sampleBarcode);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('product-sheet')), findsOneWidget);
    expect(camera.paused!.value, isTrue);
    // A second read while the sheet is open is ignored.
    camera.onCode!(sampleBarcode);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('product-sheet')), findsOneWidget);

    await tester.tapAt(const Offset(200, 20));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('product-sheet')), findsNothing);
    expect(camera.paused!.value, isFalse);
  });

  testNutriguide('a seen rationale goes straight to the camera; manual entry '
      'checks the digit', (tester) async {
    await pumpScreen(
      tester,
      const ScannerScreen(),
      productsApi: found,
      preferences: const <String, Object>{CameraRationale.key: true},
      overrides: [scanCameraProvider.overrideWithValue(_FakeCamera())],
    );
    expect(find.byKey(const Key('camera-rationale')), findsNothing);
    await tester.tap(find.byKey(const Key('scanner-manual')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('manual-barcode-field')),
      '6111000000017',
    );
    await tester.tap(find.byKey(const Key('manual-barcode-go')));
    await tester.pumpAndSettle();
    expect(find.text('رقم الباركود غير صحيح'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('manual-barcode-field')),
      sampleBarcode,
    );
    await tester.tap(find.byKey(const Key('manual-barcode-go')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('product-body')), findsOneWidget);
  });

  testNutriguide('a denied camera offers manual entry', (tester) async {
    await pumpScreen(
      tester,
      const ScannerScreen(),
      preferences: const <String, Object>{CameraRationale.key: true},
      overrides: [
        scanCameraProvider.overrideWithValue(_FakeCamera(denied: true)),
      ],
    );
    expect(find.byKey(const Key('camera-denied')), findsOneWidget);
  });

  testNutriguide('scan history lists the last scans and opens one', (
    tester,
  ) async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    await ProductsRepository(
      database,
      OutboxStore(database),
      found,
      now: () => screenNow,
    ).remember(sampleProduct);
    await pumpScreen(
      tester,
      const ScanHistoryScreen(),
      database: database,
      productsApi: found,
    );
    expect(find.byKey(const Key('scan-$sampleBarcode')), findsOneWidget);
    expect(find.byKey(const Key('grade-C')), findsOneWidget);
    await tester.tap(find.byKey(const Key('scan-$sampleBarcode')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('product-body')), findsOneWidget);
  });

  testNutriguide('empty scan history', (tester) async {
    await pumpScreen(tester, const ScanHistoryScreen());
    expect(find.byKey(const Key('scan-history-empty')), findsOneWidget);
    expect(find.text('لم تمسح أي منتج بعد'), findsOneWidget);
  });
}

class _FakeCamera extends ScanCamera {
  _FakeCamera({this.denied = false});

  final bool denied;
  ValueChanged<String>? onCode;
  ValueNotifier<bool>? torch;
  ValueNotifier<bool>? paused;

  @override
  Widget build({
    required ValueChanged<String> onCode,
    required ValueNotifier<bool> torch,
    required ValueNotifier<bool> paused,
    required WidgetBuilder denied,
  }) {
    this.onCode = onCode;
    this.torch = torch;
    this.paused = paused;
    if (this.denied) {
      return Builder(builder: denied);
    }
    return const ColoredBox(color: Colors.black);
  }
}
