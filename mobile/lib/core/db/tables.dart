import 'package:drift/drift.dart';

/// One row per language of the offline catalog.
class CatalogMeta extends Table {
  TextColumn get lang => text()();

  TextColumn get etag => text()();

  TextColumn get datasetVersion => text()();

  IntColumn get mealCount => integer()();

  DateTimeColumn get fetchedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {lang};
}

@TableIndex(name: 'meals_lang_search_key', columns: {#lang, #searchKey})
class Meals extends Table {
  TextColumn get lang => text()();

  IntColumn get mealId => integer()();

  TextColumn get name => text()();

  TextColumn get searchKey => text()();

  TextColumn get cuisine => text().nullable()();

  TextColumn get dishForm => text().nullable()();

  RealColumn get servingGrams => real()();

  IntColumn get servings => integer()();

  RealColumn get totalGrams => real()();

  RealColumn get kcal => real()();

  RealColumn get proteinG => real()();

  RealColumn get carbG => real()();

  RealColumn get fatG => real()();

  TextColumn get source => text()();

  TextColumn get datasetVersion => text()();

  @override
  Set<Column<Object>> get primaryKey => {lang, mealId};
}

class MealTags extends Table {
  TextColumn get lang => text()();

  IntColumn get mealId => integer()();

  TextColumn get tag => text()();

  @override
  Set<Column<Object>> get primaryKey => {lang, mealId, tag};

  @override
  List<String> get customConstraints => const <String>[
    'FOREIGN KEY(lang, meal_id) REFERENCES meals(lang, meal_id) ON DELETE CASCADE',
  ];
}

class MealAllergens extends Table {
  TextColumn get lang => text()();

  IntColumn get mealId => integer()();

  TextColumn get code => text()();

  @override
  Set<Column<Object>> get primaryKey => {lang, mealId, code};

  @override
  List<String> get customConstraints => const <String>[
    'FOREIGN KEY(lang, meal_id) REFERENCES meals(lang, meal_id) ON DELETE CASCADE',
  ];
}

class MealIngredients extends Table {
  TextColumn get lang => text()();

  IntColumn get mealId => integer()();

  IntColumn get position => integer()();

  IntColumn get ingredientId => integer()();

  TextColumn get name => text()();

  RealColumn get gramsPerServing => real()();

  BoolColumn get isOptional => boolean()();

  @override
  Set<Column<Object>> get primaryKey => {lang, mealId, position};

  @override
  List<String> get customConstraints => const <String>[
    'FOREIGN KEY(lang, meal_id) REFERENCES meals(lang, meal_id) ON DELETE CASCADE',
  ];
}

class MealNutrients extends Table {
  TextColumn get lang => text()();

  IntColumn get mealId => integer()();

  TextColumn get code => text()();

  TextColumn get unit => text()();

  RealColumn get per100g => real().named('per_100g').nullable()();

  RealColumn get perServing => real().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {lang, mealId, code};

  @override
  List<String> get customConstraints => const <String>[
    'FOREIGN KEY(lang, meal_id) REFERENCES meals(lang, meal_id) ON DELETE CASCADE',
  ];
}

class MealSteps extends Table {
  TextColumn get lang => text()();

  IntColumn get mealId => integer()();

  IntColumn get position => integer()();

  TextColumn get stepText => text().named('text')();

  @override
  Set<Column<Object>> get primaryKey => {lang, mealId, position};

  @override
  List<String> get customConstraints => const <String>[
    'FOREIGN KEY(lang, meal_id) REFERENCES meals(lang, meal_id) ON DELETE CASCADE',
  ];
}

class Cuisines extends Table {
  TextColumn get lang => text()();

  TextColumn get code => text()();

  TextColumn get name => text()();

  @override
  Set<Column<Object>> get primaryKey => {lang, code};
}

/// Personal. Cleared on logout and when another account signs in.
class LocalMealPrefs extends Table {
  @override
  String get tableName => 'meal_prefs';

  IntColumn get mealId => integer()();

  TextColumn get stance => text()();

  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {mealId};
}

/// Personal. Cleared on logout and when another account signs in.
class UserAllergens extends Table {
  TextColumn get code => text()();

  TextColumn get severity => text()();

  @override
  Set<Column<Object>> get primaryKey => {code};
}

/// Personal. One stored plan per local date.
class Plans extends Table {
  TextColumn get planDate => text()();

  IntColumn get planId => integer()();

  TextColumn get algorithmVersion => text()();

  DateTimeColumn get createdAt => dateTime()();

  IntColumn get kcal => integer()();

  RealColumn get proteinG => real()();

  RealColumn get carbG => real()();

  RealColumn get fatG => real()();

  IntColumn get fiberG => integer()();

  RealColumn get totalsKcal => real().nullable()();

  RealColumn get totalsProteinG => real().nullable()();

  RealColumn get totalsCarbG => real().nullable()();

  RealColumn get totalsFatG => real().nullable()();

  RealColumn get totalsFiberG => real().nullable()();

  RealColumn get totalsSaturatedFatG => real().nullable()();

  RealColumn get totalsSodiumMg => real().nullable()();

  RealColumn get totalsSugarsG => real().nullable()();

  BoolColumn get kcalWithin10pct => boolean()();

  TextColumn get solverStatus => text().nullable()();

  BoolColumn get kcalRelaxed => boolean().nullable()();

  RealColumn get solveSeconds => real().nullable()();

  IntColumn get candidateMeals => integer().nullable()();

  DateTimeColumn get fetchedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {planDate};
}

/// Personal. Items of a stored plan. Deleted with the plan.
class PlanItems extends Table {
  IntColumn get planItemId => integer()();

  TextColumn get planDate =>
      text().references(Plans, #planDate, onDelete: KeyAction.cascade)();

  IntColumn get position => integer()();

  TextColumn get slot => text()();

  IntColumn get mealId => integer()();

  TextColumn get mealName => text()();

  RealColumn get servingsMultiplier => real()();

  RealColumn get grams => real()();

  RealColumn get kcal => real()();

  RealColumn get proteinG => real()();

  RealColumn get carbG => real()();

  RealColumn get fatG => real()();

  TextColumn get reasonCodes => text()();

  BoolColumn get wasSwapped => boolean()();

  BoolColumn get logged => boolean()();

  @override
  Set<Column<Object>> get primaryKey => {planItemId};
}

/// Personal. Nutrients under the plan minimum. Deleted with the plan.
class PlanUnmetMinimums extends Table {
  TextColumn get planDate =>
      text().references(Plans, #planDate, onDelete: KeyAction.cascade)();

  TextColumn get nutrient => text()();

  RealColumn get minimum => real()();

  RealColumn get total => real().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {planDate, nutrient};
}

/// Personal. Meal windows for one local date, from the day view.
class MealWindows extends Table {
  TextColumn get windowDate => text()();

  TextColumn get slot => text()();

  TextColumn get start => text()();

  TextColumn get end => text()();

  @override
  Set<Column<Object>> get primaryKey => {windowDate, slot};
}

/// Personal. Adherence and water totals shown on Today.
class DaySummaries extends Table {
  TextColumn get summaryDate => text()();

  RealColumn get targetKcal => real().nullable()();

  RealColumn get kcal => real().nullable()();

  RealColumn get proteinG => real().nullable()();

  RealColumn get carbG => real().nullable()();

  RealColumn get fatG => real().nullable()();

  IntColumn get planItemsTotal => integer()();

  IntColumn get planItemsConsumed => integer()();

  TextColumn get status => text().nullable()();

  IntColumn get totalMl => integer()();

  IntColumn get goalMl => integer().nullable()();

  BoolColumn get requiresClinician => boolean()();

  /// USER, DEFAULT or NONE: where the water goal comes from (version 5).
  TextColumn get waterSource => text().nullable()();

  DateTimeColumn get fetchedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {summaryDate};
}

/// Personal. One cached shopping list per inclusive date range.
class ShoppingLists extends Table {
  TextColumn get rangeKey => text()();

  DateTimeColumn get fetchedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {rangeKey};
}

/// Personal. Operations waiting to be sent with `POST /sync/batch`, in [seq]
/// order. A row keeps its [opId] and payload for every retry.
class Outbox extends Table {
  @override
  String get tableName => 'outbox';

  TextColumn get opId => text()();

  IntColumn get seq => integer().unique()();

  TextColumn get opType => text()();

  TextColumn get payloadJson => text()();

  TextColumn get clientUuid => text().nullable()();

  TextColumn get entityRef => text().nullable()();

  DateTimeColumn get createdAt => dateTime()();

  IntColumn get attempts => integer().withDefault(const Constant(0))();

  TextColumn get lastErrorCode => text().nullable()();

  /// PENDING or REJECTED.
  TextColumn get state => text()();

  @override
  Set<Column<Object>> get primaryKey => {opId};
}

/// Personal. What the user ate, keyed by the id the phone generated. Server
/// nutrients stay null until the server has the log.
class ConsumptionLogs extends Table {
  TextColumn get clientUuid => text()();

  IntColumn get serverLogId => integer().nullable().unique()();

  TextColumn get kind => text()();

  IntColumn get planItemId => integer().nullable()();

  IntColumn get mealId => integer().nullable()();

  TextColumn get logDate => text()();

  TextColumn get slot => text().nullable()();

  RealColumn get servingsConsumed => real().nullable()();

  DateTimeColumn get consumedAt => dateTime()();

  TextColumn get name => text().nullable()();

  RealColumn get kcal => real().nullable()();

  RealColumn get proteinG => real().nullable()();

  RealColumn get carbG => real().nullable()();

  RealColumn get fatG => real().nullable()();

  /// PENDING, CONFIRMED, REJECTED or DELETING.
  TextColumn get state => text()();

  @override
  Set<Column<Object>> get primaryKey => {clientUuid};
}

/// Personal. Glasses of water, keyed by the id the phone generated.
class WaterLogs extends Table {
  TextColumn get clientUuid => text()();

  IntColumn get serverLogId => integer().nullable().unique()();

  IntColumn get amountMl => integer()();

  DateTimeColumn get consumedAt => dateTime()();

  TextColumn get logDate => text()();

  /// PENDING, CONFIRMED, REJECTED or DELETING.
  TextColumn get state => text()();

  @override
  Set<Column<Object>> get primaryKey => {clientUuid};
}

/// Personal. One weight per local date.
class Weights extends Table {
  TextColumn get measuredOn => text()();

  RealColumn get weightKg => real()();

  DateTimeColumn get updatedAt => dateTime()();

  /// PENDING or CONFIRMED.
  TextColumn get state => text()();

  @override
  Set<Column<Object>> get primaryKey => {measuredOn};
}

/// Personal. One day of `GET /adherence`, as the server computed it.
class AdherenceDays extends Table {
  TextColumn get date => text()();

  /// ACHIEVED, PARTIAL, NOT_ACHIEVED, or null.
  TextColumn get status => text().nullable()();

  RealColumn get completion => real().nullable()();

  RealColumn get targetKcal => real().nullable()();

  RealColumn get kcal => real().nullable()();

  RealColumn get proteinG => real().nullable()();

  RealColumn get carbG => real().nullable()();

  RealColumn get fatG => real().nullable()();

  RealColumn get fiberG => real().nullable()();

  RealColumn get saturatedFatG => real().nullable()();

  RealColumn get sodiumMg => real().nullable()();

  RealColumn get sugarsG => real().nullable()();

  TextColumn get unmetJson => text()();

  TextColumn get exceededJson => text()();

  IntColumn get planItemsTotal => integer()();

  IntColumn get planItemsConsumed => integer()();

  IntColumn get logCount => integer()();

  TextColumn get reason => text().nullable()();

  DateTimeColumn get fetchedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {date};
}

/// Personal. Badges computed on the phone (#305, #306). A row is never
/// removed while the account stays, even when its days leave the cache.
class EarnedBadges extends Table {
  @override
  String get tableName => 'earned_badges';

  TextColumn get code => text()();

  /// Device local date (YYYY-MM-DD) the badge was first detected.
  TextColumn get earnedOn => text()();

  BoolColumn get seen => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {code};
}

/// Personal. Small values such as the last streak.
class ProgressMeta extends Table {
  @override
  String get tableName => 'progress_meta';

  TextColumn get key => text()();

  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

/// Personal. Checked state stays on the phone for ingredients still in the list.
class ShoppingItems extends Table {
  TextColumn get rangeKey => text().references(
    ShoppingLists,
    #rangeKey,
    onDelete: KeyAction.cascade,
  )();

  IntColumn get ingredientId => integer()();

  TextColumn get name => text()();

  RealColumn get grams => real()();

  IntColumn get meals => integer()();

  /// Unused from version 8: ticks live in [ShoppingChecks] so the plan,
  /// today and current-meal lists share them.
  BoolColumn get checked => boolean()();

  /// USDA food group code from API 1.2.0 (version 8). Empty in older caches.
  TextColumn get categoryCode => text().withDefault(const Constant(''))();

  /// Food group name in the list's language (version 8).
  TextColumn get category => text().withDefault(const Constant(''))();

  @override
  Set<Column<Object>> get primaryKey => {rangeKey, ingredientId};
}

/// Personal (version 9). Blood-pressure and glucose readings, keyed by the
/// id the phone generated. [category] and [urgent] are computed on the
/// phone with the server's rules and replaced by the server's values.
class HealthReadings extends Table {
  TextColumn get clientUuid => text()();

  /// BLOOD_PRESSURE or GLUCOSE.
  TextColumn get kind => text()();

  IntColumn get systolic => integer().nullable()();

  IntColumn get diastolic => integer().nullable()();

  IntColumn get pulse => integer().nullable()();

  IntColumn get glucoseMgdl => integer().nullable()();

  TextColumn get glucoseContext => text().nullable()();

  TextColumn get note => text().nullable()();

  DateTimeColumn get measuredAt => dateTime()();

  DateTimeColumn get updatedAt => dateTime()();

  TextColumn get category => text()();

  BoolColumn get urgent => boolean()();

  /// PENDING, CONFIRMED, REJECTED or DELETING.
  TextColumn get state => text()();

  /// MANUAL or HEALTH_CONNECT. Default keeps rows written before version 10.
  TextColumn get source => text().withDefault(const Constant('MANUAL'))();

  TextColumn get externalId => text().nullable()();

  TextColumn get deviceName => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {clientUuid};
}

/// Personal (version 9). The last scanned products, newest first; only the
/// last 20 are kept.
class ScannedProducts extends Table {
  TextColumn get barcode => text()();

  TextColumn get name => text().nullable()();

  TextColumn get brand => text().nullable()();

  /// A to D, or null when the grade is unknown.
  TextColumn get grade => text().nullable()();

  DateTimeColumn get scannedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {barcode};
}

/// Personal (version 8). Ingredients ticked as bought within one week range
/// (`shoppingRangeKey` of the plan week), shared by every shopping scope.
class ShoppingChecks extends Table {
  TextColumn get weekKey => text()();

  IntColumn get ingredientId => integer()();

  DateTimeColumn get checkedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {weekKey, ingredientId};
}

/// Personal (version 11). Assistant conversations, kept on the device only.
class AssistantConversations extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// The first question of the conversation.
  TextColumn get title => text()();

  DateTimeColumn get updatedAt => dateTime()();
}

/// Personal (version 11). One bubble of an assistant conversation.
class AssistantMessages extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get conversationId => integer().references(
    AssistantConversations,
    #id,
    onDelete: KeyAction.cascade,
  )();

  /// `user` or `assistant`.
  TextColumn get role => text()();

  TextColumn get body => text()();

  /// Cards and sources of an assistant reply as JSON, null for a question.
  TextColumn get cardJson => text().nullable()();

  DateTimeColumn get createdAt => dateTime()();
}
