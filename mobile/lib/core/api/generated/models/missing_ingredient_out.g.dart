// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'missing_ingredient_out.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

MissingIngredientOut _$MissingIngredientOutFromJson(
  Map<String, dynamic> json,
) => MissingIngredientOut(
  ingredientId: (json['ingredient_id'] as num).toInt(),
  name: json['name'] as String,
);

Map<String, dynamic> _$MissingIngredientOutToJson(
  MissingIngredientOut instance,
) => <String, dynamic>{
  'ingredient_id': instance.ingredientId,
  'name': instance.name,
};
