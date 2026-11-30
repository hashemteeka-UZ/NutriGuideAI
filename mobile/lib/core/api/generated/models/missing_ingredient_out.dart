// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'missing_ingredient_out.g.dart';

@JsonSerializable()
class MissingIngredientOut {
  const MissingIngredientOut({
    required this.ingredientId,
    required this.name,
  });
  
  factory MissingIngredientOut.fromJson(Map<String, Object?> json) => _$MissingIngredientOutFromJson(json);
  
  @JsonKey(name: 'ingredient_id')
  final int ingredientId;
  final String name;

  Map<String, Object?> toJson() => _$MissingIngredientOutToJson(this);
}
