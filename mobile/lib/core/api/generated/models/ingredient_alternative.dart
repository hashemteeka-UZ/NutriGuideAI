// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'ingredient_alternative.g.dart';

@JsonSerializable()
class IngredientAlternative {
  const IngredientAlternative({
    required this.ingredientId,
    required this.label,
  });

  factory IngredientAlternative.fromJson(Map<String, Object?> json) =>
      _$IngredientAlternativeFromJson(json);

  @JsonKey(name: 'ingredient_id')
  final int ingredientId;
  final String label;

  Map<String, Object?> toJson() => _$IngredientAlternativeToJson(this);
}
