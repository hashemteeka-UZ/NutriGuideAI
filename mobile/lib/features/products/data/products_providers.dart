import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database_provider.dart';
import '../../../core/network/dio_provider.dart';
import '../../logging/data/logging_providers.dart';
import '../../plan/data/plan_providers.dart';
import '../domain/product.dart';
import 'products_repository.dart';

final productsApiProvider = Provider<ProductsApi>((ref) {
  return ProductsApi(ref.watch(dioProvider));
});

final productsRepositoryProvider = Provider<ProductsRepository>((ref) {
  return ProductsRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(outboxStoreProvider),
    ref.watch(productsApiProvider),
    now: ref.watch(planClockProvider),
    onAction: () => ref.read(syncTriggerProvider).soon(),
  );
});

final scanHistoryProvider = StreamProvider<List<ScanEntry>>((ref) {
  return ref.watch(productsRepositoryProvider).watchHistory();
});

/// One lookup per barcode while the sheet is open; a retry invalidates it.
final productLookupProvider = FutureProvider.autoDispose
    .family<Product, String>((ref, String barcode) {
      return ref.watch(productsRepositoryProvider).lookup(barcode);
    });
