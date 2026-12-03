import 'package:dio/dio.dart';
import 'package:drift/drift.dart';

import '../../../core/api/generated/models/product_out.dart';
import '../../../core/api/manual/sync_models.dart';
import '../../../core/db/app_database.dart' as db;
import '../../../core/network/app_failure.dart';
import '../../../core/sync/outbox_store.dart';
import '../../../core/sync/sync_engine.dart';
import '../../plan/domain/plan_dates.dart';
import '../domain/product.dart';

/// `GET /products/{barcode}` and `POST /products/{barcode}/label`.
class ProductsApi {
  ProductsApi(this._dio);

  final Dio _dio;

  Future<Product> lookup(String barcode) {
    return _guard(() async {
      final response = await _dio.get<Object>('/api/v1/products/$barcode');
      return _product(response.data);
    });
  }

  Future<Product> saveLabel(String barcode, LabelDraft draft) {
    return _guard(() async {
      final response = await _dio.post<Object>(
        '/api/v1/products/$barcode/label',
        data: <String, Object?>{
          'name': ?draft.name,
          'serving_g': ?draft.servingG,
          'is_drink': draft.isDrink,
          'per100': <String, Object?>{
            'energy_kcal': draft.kcal,
            'fat_g': ?draft.fatG,
            'sat_fat_g': ?draft.satFatG,
            'sugars_g': ?draft.sugarsG,
            'salt_g': ?draft.saltG,
            'carbs_g': ?draft.carbsG,
            'protein_g': ?draft.proteinG,
          },
        },
      );
      return _product(response.data);
    });
  }

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on ProductException {
      rethrow;
    } on DioException catch (error) {
      throw switch (mapDioException(error)) {
        NetworkUnavailable() ||
        Timeout() => const ProductException('NETWORK', network: true),
        ApiProblem(:final code) => ProductException(code),
        UnexpectedResponse() => const ProductException('UNEXPECTED'),
      };
    }
  }

  Product _product(Object? data) {
    if (data is! Map) {
      throw const ProductException('UNEXPECTED');
    }
    return productFromOut(ProductOut.fromJson(Map<String, Object?>.from(data)));
  }
}

Product productFromOut(ProductOut out) {
  final evaluation = out.evaluation;
  final lights = evaluation.lights;
  final basis = evaluation.lightBasis;
  double? number(num? value) => value?.toDouble();
  return Product(
    barcode: out.barcode,
    name: out.nameAr ?? out.name,
    brand: out.brand,
    imageUrl: out.imageUrl,
    servingG: number(out.servingG),
    isDrink: out.isDrink,
    grade: evaluation.grade?.json,
    gradeCappedBy: evaluation.gradeCappedBy?.json,
    per100: Per100(
      kcal: number(out.per100.energyKcal) ?? 0,
      fatG: number(out.per100.fatG),
      satFatG: number(out.per100.satFatG),
      sugarsG: number(out.per100.sugarsG),
      saltG: number(out.per100.saltG),
      carbsG: number(out.per100.carbsG),
      proteinG: number(out.per100.proteinG),
    ),
    lights: <Nutrient, LightLevel>{
      Nutrient.fat: lightLevel(lights.fat.json),
      Nutrient.saturates: lightLevel(lights.saturates.json),
      Nutrient.sugars: lightLevel(lights.sugars.json),
      Nutrient.salt: lightLevel(lights.salt.json),
    },
    perPortionLights: <Nutrient>{
      if (basis?.fat.json == 'PER_PORTION') Nutrient.fat,
      if (basis?.saturates.json == 'PER_PORTION') Nutrient.saturates,
      if (basis?.sugars.json == 'PER_PORTION') Nutrient.sugars,
      if (basis?.salt.json == 'PER_PORTION') Nutrient.salt,
    },
    reasons: <ProductReason>[
      for (final reason in evaluation.reasons)
        ProductReason(
          nutrient: Nutrient.values.firstWhere(
            (Nutrient n) => n.name == reason.nutrient.json,
            orElse: () => Nutrient.fat,
          ),
          level: lightLevel(reason.level.json),
          per100: reason.per100.toDouble(),
          perPortion: reason.basis.json == 'PER_PORTION',
          perPortionAmount: number(reason.perPortion),
          condition: reason.condition,
        ),
    ],
    allergenConflicts: evaluation.allergenConflicts,
  );
}

class ProductsRepository {
  ProductsRepository(
    this._database,
    this._outbox,
    this._api, {
    DateTime Function()? now,
    this._onAction,
  }) : _now = now ?? DateTime.now;

  static const historyLimit = 20;

  final db.AppDatabase _database;
  final OutboxStore _outbox;
  final ProductsApi _api;
  final DateTime Function() _now;
  final void Function()? _onAction;

  Future<Product> lookup(String barcode) async {
    if (!validBarcode(barcode)) {
      throw const ProductException('VALIDATION_ERROR');
    }
    final product = await _api.lookup(barcode);
    await remember(product);
    return product;
  }

  Future<Product> saveLabel(String barcode, LabelDraft draft) async {
    if (!validBarcode(barcode) || !draft.valid) {
      throw const ProductException('VALIDATION_ERROR');
    }
    final product = await _api.saveLabel(barcode, draft);
    await remember(product);
    return product;
  }

  /// Keeps the scan in the local history (the last [historyLimit]).
  Future<void> remember(Product product) async {
    await _database.transaction(() async {
      await _database
          .into(_database.scannedProducts)
          .insertOnConflictUpdate(
            db.ScannedProductsCompanion.insert(
              barcode: product.barcode,
              name: Value(product.name),
              brand: Value(product.brand),
              grade: Value(product.grade),
              scannedAt: _now().toUtc(),
            ),
          );
      await _database.customStatement(
        'DELETE FROM scanned_products WHERE barcode NOT IN '
        '(SELECT barcode FROM scanned_products '
        'ORDER BY scanned_at DESC LIMIT $historyLimit)',
      );
    });
  }

  Stream<List<ScanEntry>> watchHistory() {
    final query = _database.select(_database.scannedProducts)
      ..orderBy(<OrderClauseGenerator<db.$ScannedProductsTable>>[
        (t) => OrderingTerm.desc(t.scannedAt),
      ])
      ..limit(historyLimit);
    return query.watch().map(
      (List<db.ScannedProduct> rows) => <ScanEntry>[
        for (final row in rows)
          ScanEntry(
            barcode: row.barcode,
            name: row.name,
            brand: row.brand,
            grade: row.grade,
            scannedAt: row.scannedAt.toLocal(),
          ),
      ],
    );
  }

  /// Logs [grams] of [product] as a DISH outside the catalog. The phone's
  /// estimate shows until the server returns its nutrients.
  Future<void> logPortion(Product product, double grams) async {
    if (grams <= 0 || grams > 3000) {
      throw const ProductException('VALIDATION_ERROR');
    }
    final at = _now();
    final share = grams / 100;
    double? scaled(double? value) => value == null ? null : value * share;
    final label = _label(product.title);
    await _database.transaction(() async {
      final clientUuid = _outbox.newId();
      await _database
          .into(_database.consumptionLogs)
          .insert(
            db.ConsumptionLogsCompanion.insert(
              clientUuid: clientUuid,
              kind: 'DISH',
              logDate: isoDate(dateOnly(at)),
              consumedAt: at.toUtc(),
              name: Value(label),
              kcal: Value(product.per100.kcal * share),
              proteinG: Value(scaled(product.per100.proteinG)),
              carbG: Value(scaled(product.per100.carbsG)),
              fatG: Value(scaled(product.per100.fatG)),
              state: logPending,
            ),
          );
      await _outbox.enqueue(
        DishLogCreateOp(
          opId: _outbox.newId(),
          clientUuid: clientUuid,
          label: label,
          items: <DishPart>[
            DishPart(
              label: label,
              grams: grams,
              productBarcode: product.barcode,
            ),
          ],
          consumedAt: at,
        ),
        clientUuid: clientUuid,
        entityRef: consumptionRef(clientUuid),
      );
    });
    _onAction?.call();
  }

  static String _label(String value) {
    final trimmed = value.trim();
    return trimmed.length <= 120 ? trimmed : trimmed.substring(0, 120);
  }
}
