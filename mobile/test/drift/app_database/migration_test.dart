// dart format width=80
// ignore_for_file: unused_local_variable, unused_import
import 'package:drift/drift.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutriguide/core/db/app_database.dart';

import 'generated/schema.dart';

import 'generated/schema_v1.dart' as v1;
import 'generated/schema_v10.dart' as v10;
import 'generated/schema_v11.dart' as v11;
import 'generated/schema_v2.dart' as v2;
import 'generated/schema_v6.dart' as v6;
import 'generated/schema_v7.dart' as v7;
import 'generated/schema_v8.dart' as v8;
import 'generated/schema_v9.dart' as v9;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() {
    verifier = SchemaVerifier(GeneratedHelper());
  });

  group('simple database migrations', () {
    // These simple tests verify all possible schema updates with a simple (no
    // data) migration. This is a quick way to ensure that written database
    // migrations properly alter the schema.
    const versions = GeneratedHelper.versions;
    for (final (i, fromVersion) in versions.indexed) {
      group('from $fromVersion', () {
        for (final toVersion in versions.skip(i + 1)) {
          test('to $toVersion', () async {
            final schema = await verifier.schemaAt(fromVersion);
            final db = AppDatabase(schema.newConnection());
            await verifier.migrateAndValidate(db, toVersion);
            await db.close();
          });
        }
      });
    }
  });

  // The following template shows how to write tests ensuring your migrations
  // preserve existing data.
  // Testing this can be useful for migrations that change existing columns
  // (e.g. by alterating their type or constraints). Migrations that only add
  // tables or columns typically don't need these advanced tests. For more
  // information, see https://drift.simonbinder.eu/migrations/tests/#verifying-data-integrity
  // TODO: This generated template shows how these tests could be written. Adopt
  // it to your own needs when testing migrations with data integrity.
  test('v6 to v7 adds earned_badges and keeps progress_meta', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 6,
      newVersion: 7,
      createOld: v6.DatabaseAtV6.new,
      createNew: v7.DatabaseAtV7.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(
          oldDb.progressMeta,
          v6.ProgressMetaCompanion.insert(key: 'streak', value: '4'),
        );
      },
      validateItems: (newDb) async {
        final rows = await newDb.select(newDb.progressMeta).get();
        expect(rows.single.value, '4');
        expect(await newDb.select(newDb.earnedBadges).get(), isEmpty);
      },
    );
  });

  test('v7 to v8 moves shopping ticks to shopping_checks', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 7,
      newVersion: 8,
      createOld: v7.DatabaseAtV7.new,
      createNew: v8.DatabaseAtV8.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(
          oldDb.shoppingLists,
          v7.ShoppingListsCompanion.insert(
            rangeKey: '2026-10-24_2026-10-30',
            fetchedAt: 1761264000,
          ),
        );
        batch.insertAll(oldDb.shoppingItems, [
          v7.ShoppingItemsCompanion.insert(
            rangeKey: '2026-10-24_2026-10-30',
            ingredientId: 1,
            name: 'tomato',
            grams: 350,
            meals: 2,
            checked: 1,
          ),
          v7.ShoppingItemsCompanion.insert(
            rangeKey: '2026-10-24_2026-10-30',
            ingredientId: 2,
            name: 'onion',
            grams: 1200,
            meals: 1,
            checked: 0,
          ),
        ]);
      },
      validateItems: (newDb) async {
        final items = await newDb.select(newDb.shoppingItems).get();
        expect(items, hasLength(2));
        expect(items.every((row) => row.categoryCode == ''), isTrue);
        final checks = await newDb.select(newDb.shoppingChecks).get();
        expect(checks.single.weekKey, '2026-10-24_2026-10-30');
        expect(checks.single.ingredientId, 1);
      },
    );
  });

  test('v8 to v9 adds health_readings and scanned_products', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 8,
      newVersion: 9,
      createOld: v8.DatabaseAtV8.new,
      createNew: v9.DatabaseAtV9.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(
          oldDb.weights,
          v8.WeightsCompanion.insert(
            measuredOn: '2026-11-20',
            weightKg: 81.5,
            updatedAt: 1763625600,
            state: 'CONFIRMED',
          ),
        );
      },
      validateItems: (newDb) async {
        final weights = await newDb.select(newDb.weights).get();
        expect(weights.single.weightKg, 81.5);
        expect(await newDb.select(newDb.healthReadings).get(), isEmpty);
        expect(await newDb.select(newDb.scannedProducts).get(), isEmpty);
      },
    );
  });

  test('v10 to v11 adds the assistant history tables', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 10,
      newVersion: 11,
      createOld: v10.DatabaseAtV10.new,
      createNew: v11.DatabaseAtV11.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(
          oldDb.scannedProducts,
          v10.ScannedProductsCompanion.insert(
            barcode: '6111000000001',
            scannedAt: 1764489600,
          ),
        );
      },
      validateItems: (newDb) async {
        final products = await newDb.select(newDb.scannedProducts).get();
        expect(products.single.barcode, '6111000000001');
        expect(await newDb.select(newDb.assistantConversations).get(), isEmpty);
        expect(await newDb.select(newDb.assistantMessages).get(), isEmpty);
      },
    );
  });

  test('migration from v1 to v2 does not corrupt data', () async {
    // Add data to insert into the old database, and the expected rows after the
    // migration.
    // TODO: Fill these lists

    await verifier.testWithDataIntegrity(
      oldVersion: 1,
      newVersion: 2,
      createOld: v1.DatabaseAtV1.new,
      createNew: v2.DatabaseAtV2.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {},
      validateItems: (newDb) async {},
    );
  });
}
