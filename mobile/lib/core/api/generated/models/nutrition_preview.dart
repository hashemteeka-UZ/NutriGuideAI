// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'nutrition_preview.g.dart';

/// Totals for the plate. A missing nutrient is null, never zero.
@JsonSerializable()
class NutritionPreview {
  const NutritionPreview({
    this.complete = false,
    this.carbsG,
    this.energyKcal,
    this.fatG,
    this.proteinG,
    this.sodiumMg,
  });

  factory NutritionPreview.fromJson(Map<String, Object?> json) =>
      _$NutritionPreviewFromJson(json);

  @JsonKey(name: 'carbs_g')
  final num? carbsG;
  final bool complete;
  @JsonKey(name: 'energy_kcal')
  final num? energyKcal;
  @JsonKey(name: 'fat_g')
  final num? fatG;
  @JsonKey(name: 'protein_g')
  final num? proteinG;
  @JsonKey(name: 'sodium_mg')
  final num? sodiumMg;

  Map<String, Object?> toJson() => _$NutritionPreviewToJson(this);
}
