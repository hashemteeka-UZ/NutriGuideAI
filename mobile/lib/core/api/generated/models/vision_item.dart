// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'ingredient_alternative.dart';
import 'vision_item_confidence.dart';

part 'vision_item.g.dart';

@JsonSerializable()
class VisionItem {
  const VisionItem({
    required this.confidence,
    required this.grams,
    required this.nameAr,
    required this.nameEn,
    this.alternatives,
    this.ingredientId,
    this.ingredientLabel,
  });

  factory VisionItem.fromJson(Map<String, Object?> json) =>
      _$VisionItemFromJson(json);

  final List<IngredientAlternative>? alternatives;
  final VisionItemConfidence confidence;
  final num grams;
  @JsonKey(name: 'ingredient_id')
  final int? ingredientId;
  @JsonKey(name: 'ingredient_label')
  final String? ingredientLabel;
  @JsonKey(name: 'name_ar')
  final String nameAr;
  @JsonKey(name: 'name_en')
  final String nameEn;

  Map<String, Object?> toJson() => _$VisionItemToJson(this);
}
