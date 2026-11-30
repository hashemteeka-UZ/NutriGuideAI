// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'catalog_candidate.dart';
import 'meal_vision_out_confidence.dart';
import 'meal_vision_out_slot.dart';
import 'nutrition_preview.dart';
import 'safety_verdict.dart';
import 'vision_item.dart';

part 'meal_vision_out.g.dart';

/// What the photo shows, the catalog matches, and a nutrition preview. `model` answered.
@JsonSerializable()
class MealVisionOut {
  const MealVisionOut({
    required this.candidates,
    required this.confidence,
    required this.dishNameAr,
    required this.dishNameEn,
    required this.isFood,
    required this.items,
    required this.model,
    required this.nutrition,
    required this.safety,
    required this.slot,
  });

  factory MealVisionOut.fromJson(Map<String, Object?> json) =>
      _$MealVisionOutFromJson(json);

  final List<CatalogCandidate> candidates;
  final MealVisionOutConfidence confidence;
  @JsonKey(name: 'dish_name_ar')
  final String dishNameAr;
  @JsonKey(name: 'dish_name_en')
  final String dishNameEn;
  @JsonKey(name: 'is_food')
  final bool isFood;
  final List<VisionItem> items;
  final String model;
  final NutritionPreview nutrition;
  final SafetyVerdict safety;
  final MealVisionOutSlot slot;

  Map<String, Object?> toJson() => _$MealVisionOutToJson(this);
}
