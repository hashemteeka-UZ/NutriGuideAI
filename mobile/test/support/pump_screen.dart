import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nutriguide/core/db/app_database.dart';
import 'package:nutriguide/core/db/database_provider.dart';
import 'package:nutriguide/core/l10n/app_localizations.dart';
import 'package:nutriguide/core/sync/outbox_store.dart';
import 'package:nutriguide/core/theme/app_theme.dart';
import 'package:nutriguide/features/health/data/health_providers.dart';
import 'package:nutriguide/features/health/data/health_repository.dart';
import 'package:nutriguide/features/health/domain/reading.dart';
import 'package:nutriguide/features/health/presentation/readings_chart.dart';
import 'package:nutriguide/features/health/presentation/readings_screen.dart';
import 'package:nutriguide/features/plan/data/plan_providers.dart';
import 'package:nutriguide/features/products/data/products_providers.dart';
import 'package:nutriguide/features/products/data/products_repository.dart';
import 'package:nutriguide/features/products/domain/product.dart';
import 'package:nutriguide/features/products/presentation/label_form_screen.dart';
import 'package:nutriguide/features/products/presentation/scan_history_screen.dart';
import 'package:nutriguide/features/products/presentation/scanner_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

final screenNow = DateTime(2026, 11, 20, 9);

/// Mounts [screen] alone, in Arabic, with an in-memory database, the
/// health and product repositories on it, and the routes it can push.
Future<AppDatabase> pumpScreen(
  WidgetTester tester,
  Widget screen, {
  AppDatabase? database,
  HealthApi? healthApi,
  ProductsApi? productsApi,
  Map<String, Object> preferences = const <String, Object>{},
  List<Override> overrides = const <Override>[],
  Locale locale = const Locale('ar'),
  ThemeData? theme,
  Size logicalSize = const Size(400, 900),
}) async {
  SharedPreferences.setMockInitialValues(preferences);
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  tester.view.physicalSize = logicalSize;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final db = database ?? AppDatabase(NativeDatabase.memory());
  if (database == null) {
    addTearDown(db.close);
  }
  final outbox = OutboxStore(db, now: () => screenNow);
  final router = GoRouter(
    routes: <RouteBase>[
      GoRoute(path: '/', builder: (_, _) => screen),
      GoRoute(
        path: '/health',
        builder: (_, GoRouterState state) => ReadingsScreen(
          initialKind: ReadingKind.fromWire(
            state.uri.queryParameters['kind'] ?? '',
          ),
        ),
      ),
      GoRoute(
        path: '/health/chart',
        builder: (_, GoRouterState state) => ReadingsChartScreen(
          initialKind: ReadingKind.fromWire(
            state.uri.queryParameters['kind'] ?? '',
          ),
        ),
      ),
      GoRoute(path: '/scan', builder: (_, _) => const ScannerScreen()),
      GoRoute(
        path: '/scan/history',
        builder: (_, _) => const ScanHistoryScreen(),
      ),
      GoRoute(
        path: '/scan/label/:barcode',
        builder: (_, GoRouterState state) =>
            LabelFormScreen(barcode: state.pathParameters['barcode']!),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      retry: (int retryCount, Object error) => null,
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        planClockProvider.overrideWithValue(() => screenNow),
        conditionNamesProvider.overrideWith(
          (ref) async => const <String, String>{'HYPERTENSION': 'ضغط الدم'},
        ),
        healthRepositoryProvider.overrideWithValue(
          HealthRepository(
            db,
            outbox,
            healthApi ?? OfflineHealthApi(),
            now: () => screenNow,
          ),
        ),
        productsRepositoryProvider.overrideWithValue(
          ProductsRepository(
            db,
            outbox,
            productsApi ?? FakeProductsApi(),
            now: () => screenNow,
          ),
        ),
        ...overrides,
      ],
      child: MaterialApp.router(
        locale: locale,
        theme: theme ?? AppTheme.light(),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return db;
}

class OfflineHealthApi extends HealthApi {
  OfflineHealthApi() : super(Dio());

  @override
  Future<ReadingInsights> insights({int days = 30}) async {
    throw const HealthException('NETWORK', network: true);
  }
}

class FixedHealthApi extends HealthApi {
  FixedHealthApi(this.answer) : super(Dio());

  final ReadingInsights answer;

  @override
  Future<ReadingInsights> insights({int days = 30}) async => answer;
}

/// Answers lookups from [products]; anything else is not found.
class FakeProductsApi extends ProductsApi {
  FakeProductsApi({this.products = const <String, Product>{}, this.error})
    : super(Dio());

  final Map<String, Product> products;

  /// Thrown for every lookup when set, such as NETWORK.
  final String? error;
  final List<LabelDraft> labels = <LabelDraft>[];

  @override
  Future<Product> lookup(String barcode) async {
    final code = error;
    if (code != null) {
      throw ProductException(code, network: code == 'NETWORK');
    }
    final product = products[barcode];
    if (product == null) {
      throw const ProductException('PRODUCT_NOT_FOUND');
    }
    return product;
  }

  @override
  Future<Product> saveLabel(String barcode, LabelDraft draft) async {
    labels.add(draft);
    return Product(
      barcode: barcode,
      name: draft.name,
      per100: Per100(kcal: draft.kcal, sugarsG: draft.sugarsG),
      lights: const <Nutrient, LightLevel>{},
      perPortionLights: const <Nutrient>{},
      reasons: const <ProductReason>[],
      allergenConflicts: const <String>[],
      isDrink: draft.isDrink,
    );
  }
}

/// A juice graded C: sugars HIGH for the portion, salt LOW.
const sampleBarcode = '6111000000014';

const sampleProduct = Product(
  barcode: sampleBarcode,
  name: 'عصير برتقال',
  brand: 'مزرعتي',
  servingG: 250,
  isDrink: true,
  grade: 'C',
  gradeCappedBy: 'HIGH_LIGHT',
  per100: Per100(kcal: 44, fatG: 0.1, satFatG: 0, sugarsG: 9.2, saltG: 0.02),
  lights: <Nutrient, LightLevel>{
    Nutrient.fat: LightLevel.low,
    Nutrient.saturates: LightLevel.low,
    Nutrient.sugars: LightLevel.high,
    Nutrient.salt: LightLevel.low,
  },
  perPortionLights: <Nutrient>{Nutrient.sugars},
  reasons: <ProductReason>[
    ProductReason(
      nutrient: Nutrient.sugars,
      level: LightLevel.high,
      per100: 9.2,
      perPortion: true,
      perPortionAmount: 23,
    ),
  ],
  allergenConflicts: <String>['MILK'],
);
