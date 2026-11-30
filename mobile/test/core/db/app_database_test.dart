import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutriguide/core/db/app_database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('opens an in-memory database at schema version 11', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    expect(database.schemaVersion, 11);
    final tables = await database
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%' ORDER BY name",
        )
        .map((row) => row.read<String>('name'))
        .get();
    expect(tables, <String>[
      'adherence_days',
      'assistant_conversations',
      'assistant_messages',
      'catalog_meta',
      'consumption_logs',
      'cuisines',
      'day_summaries',
      'earned_badges',
      'health_readings',
      'meal_allergens',
      'meal_ingredients',
      'meal_nutrients',
      'meal_prefs',
      'meal_steps',
      'meal_tags',
      'meal_windows',
      'meals',
      'outbox',
      'plan_items',
      'plan_unmet_minimums',
      'plans',
      'progress_meta',
      'scanned_products',
      'shopping_checks',
      'shopping_items',
      'shopping_lists',
      'user_allergens',
      'water_logs',
      'weights',
    ]);
  });
}
