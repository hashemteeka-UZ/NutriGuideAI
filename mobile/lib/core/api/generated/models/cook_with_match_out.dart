// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'meal_summary.dart';
import 'missing_ingredient_out.dart';

part 'cook_with_match_out.g.dart';

@JsonSerializable()
class CookWithMatchOut {
  const CookWithMatchOut({
    required this.haveCount,
    required this.meal,
    required this.missing,
    required this.slots,
    required this.totalCount,
  });

  factory CookWithMatchOut.fromJson(Map<String, Object?> json) =>
      _$CookWithMatchOutFromJson(json);

  @JsonKey(name: 'have_count')
  final int haveCount;
  final MealSummary meal;
  final List<MissingIngredientOut> missing;
  final List<String> slots;
  @JsonKey(name: 'total_count')
  final int totalCount;

  Map<String, Object?> toJson() => _$CookWithMatchOutToJson(this);
}
