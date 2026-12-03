import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutriguide/core/db/app_database.dart';
import 'package:nutriguide/core/sync/outbox_store.dart';
import 'package:nutriguide/features/products/data/products_repository.dart';
import 'package:nutriguide/features/products/domain/product.dart';

import '../../support/pump_screen.dart';

void main() {
  test('barcodes need 8 to 14 digits and a right GTIN check digit', () {
    expect(validBarcode('4006381333931'), isTrue);
    expect(validBarcode(sampleBarcode), isTrue);
    expect(validBarcode('96385074'), isTrue);
    expect(validBarcode('036000291452'), isTrue);
    expect(validBarcode('4006381333932'), isFalse);
    expect(validBarcode('1234567'), isFalse);
    expect(validBarcode('40063813339a1'), isFalse);
  });

  test('portion facts scale the label per 100', () {
    final facts = portionFacts(
      const Per100(kcal: 44, sugarsG: 9.2, saltG: 0.02),
      250,
    );
    expect(facts.kcal, closeTo(110, 0.001));
    expect(facts.sugarsG, closeTo(23, 0.001));
    expect(facts.saltG, closeTo(0.05, 0.0001));
    expect(portionFacts(const Per100(kcal: 100), 50).sugarsG, isNull);
  });

  test('a label draft stays inside the API ranges', () {
    expect(const LabelDraft(kcal: 250, sugarsG: 12).valid, isTrue);
    expect(const LabelDraft(kcal: 950).valid, isFalse);
    expect(const LabelDraft(kcal: 100, saltG: 120).valid, isFalse);
    expect(const LabelDraft(kcal: 100, servingG: 0).valid, isFalse);
  });

  group('repository', () {
    late AppDatabase database;
    late OutboxStore outbox;
    late ProductsRepository repository;
    var clock = screenNow;

    setUp(() {
      database = AppDatabase(NativeDatabase.memory());
      outbox = OutboxStore(database);
      clock = screenNow;
      repository = ProductsRepository(
        database,
        outbox,
        FakeProductsApi(
          products: const <String, Product>{sampleBarcode: sampleProduct},
        ),
        now: () => clock,
      );
    });

    tearDown(() => database.close());

    test('a lookup is remembered; history keeps the last 20', () async {
      await repository.lookup(sampleBarcode);
      for (var i = 0; i < 25; i++) {
        clock = clock.add(const Duration(minutes: 1));
        await repository.remember(
          Product(
            barcode: 'code-$i',
            per100: const Per100(kcal: 1),
            lights: const <Nutrient, LightLevel>{},
            perPortionLights: const <Nutrient>{},
            reasons: const <ProductReason>[],
            allergenConflicts: const <String>[],
            isDrink: false,
          ),
        );
      }
      final history = await repository.watchHistory().first;
      expect(history, hasLength(20));
      expect(history.first.barcode, 'code-24');
      expect(
        history.map((ScanEntry e) => e.barcode),
        isNot(contains(sampleBarcode)),
      );
      expect(
        await database.select(database.scannedProducts).get(),
        hasLength(20),
      );
    });

    test('a bad barcode is refused before any request', () async {
      await expectLater(
        repository.lookup('4006381333932'),
        throwsA(
          isA<ProductException>().having(
            (ProductException e) => e.code,
            'code',
            'VALIDATION_ERROR',
          ),
        ),
      );
    });

    test(
      'a logged portion is a DISH with the barcode, through the outbox',
      () async {
        await repository.logPortion(sampleProduct, 375);
        final row = await database.select(database.consumptionLogs).getSingle();
        expect(row.kind, 'DISH');
        expect(row.state, 'PENDING');
        expect(row.name, 'عصير برتقال');
        expect(row.kcal, closeTo(165, 0.001));
        final op = (await outbox.pending(10)).single;
        expect(op.opType, 'CONSUMPTION_CREATE');
        final log = op.payload['log']! as Map<String, Object?>;
        expect(log['kind'], 'DISH');
        expect(log['client_uuid'], row.clientUuid);
        final item = (log['items']! as List<Object?>).single! as Map;
        expect(item['product_barcode'], sampleBarcode);
        expect(item['grams'], 375);
      },
    );
  });
}
