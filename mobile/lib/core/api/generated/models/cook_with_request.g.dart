// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'cook_with_request.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CookWithRequest _$CookWithRequestFromJson(Map<String, dynamic> json) =>
    CookWithRequest(
      ingredientIds: (json['ingredient_ids'] as List<dynamic>)
          .map((e) => (e as num).toInt())
          .toList(),
    );

Map<String, dynamic> _$CookWithRequestToJson(CookWithRequest instance) =>
    <String, dynamic>{'ingredient_ids': instance.ingredientIds};
