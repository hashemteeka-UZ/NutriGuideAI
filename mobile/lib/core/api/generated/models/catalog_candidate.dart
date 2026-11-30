// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'nutrition_preview.dart';
import 'safety_verdict.dart';

part 'catalog_candidate.g.dart';

@JsonSerializable()
class CatalogCandidate {
  const CatalogCandidate({
    required this.mealId,
    required this.name,
    required this.nutrition,
    required this.safety,
    required this.score,
  });

  factory CatalogCandidate.fromJson(Map<String, Object?> json) =>
      _$CatalogCandidateFromJson(json);

  @JsonKey(name: 'meal_id')
  final int mealId;
  final String name;
  final NutritionPreview nutrition;
  final SafetyVerdict safety;
  final num score;

  Map<String, Object?> toJson() => _$CatalogCandidateToJson(this);
}
