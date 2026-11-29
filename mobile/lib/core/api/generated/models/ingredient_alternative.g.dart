// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'ingredient_alternative.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

IngredientAlternative _$IngredientAlternativeFromJson(
  Map<String, dynamic> json,
) => IngredientAlternative(
  ingredientId: (json['ingredient_id'] as num).toInt(),
  label: json['label'] as String,
);

Map<String, dynamic> _$IngredientAlternativeToJson(
  IngredientAlternative instance,
) => <String, dynamic>{
  'ingredient_id': instance.ingredientId,
  'label': instance.label,
};
