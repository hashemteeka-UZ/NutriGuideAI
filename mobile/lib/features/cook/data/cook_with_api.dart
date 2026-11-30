import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/generated/models/cook_with_out.dart';
import '../../../core/network/dio_provider.dart';
import '../domain/cook_with.dart';

/// `GET /ingredients` for the picker and `POST /meals/cook-with`.
class CookWithApi {
  CookWithApi(this._dio);

  final Dio _dio;

  Future<List<CookIngredient>> search(String query) async {
    final response = await _dio.get<Object>(
      '/api/v1/ingredients',
      queryParameters: <String, Object>{'q': query, 'limit': 8},
    );
    final data = response.data;
    final items = data is Map ? data['items'] : null;
    if (items is! List) {
      return const <CookIngredient>[];
    }
    return <CookIngredient>[
      for (final item in items)
        if (item is Map && item['ingredient_id'] is num)
          CookIngredient(
            id: (item['ingredient_id'] as num).toInt(),
            name: item['name'] as String? ?? '',
          ),
    ];
  }

  Future<CookWithResult> find(List<int> ingredientIds) async {
    final response = await _dio.post<Object>(
      '/api/v1/meals/cook-with',
      data: <String, Object>{'ingredient_ids': ingredientIds},
    );
    final data = response.data;
    if (data is! Map) {
      throw const FormatException('cook with');
    }
    return cookWithResult(CookWithOut.fromJson(data.cast<String, Object?>()));
  }
}

CookWithResult cookWithResult(CookWithOut out) {
  return CookWithResult(
    remainingKcal: out.remainingKcal,
    matches: <CookMatch>[
      for (final match in out.matches)
        CookMatch(
          mealId: match.meal.mealId,
          name: match.meal.name,
          kcal: match.meal.kcal.toDouble(),
          haveCount: match.haveCount,
          totalCount: match.totalCount,
          missing: <String>[for (final item in match.missing) item.name],
          slots: match.slots,
        ),
    ],
  );
}

final cookWithApiProvider = Provider<CookWithApi>((ref) {
  return CookWithApi(ref.watch(dioProvider));
});
