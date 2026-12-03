// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'cook_with_match_out.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CookWithMatchOut _$CookWithMatchOutFromJson(Map<String, dynamic> json) =>
    CookWithMatchOut(
      haveCount: (json['have_count'] as num).toInt(),
      meal: MealSummary.fromJson(json['meal'] as Map<String, dynamic>),
      missing: (json['missing'] as List<dynamic>)
          .map((e) => MissingIngredientOut.fromJson(e as Map<String, dynamic>))
          .toList(),
      slots: (json['slots'] as List<dynamic>).map((e) => e as String).toList(),
      totalCount: (json['total_count'] as num).toInt(),
    );

Map<String, dynamic> _$CookWithMatchOutToJson(CookWithMatchOut instance) =>
    <String, dynamic>{
      'have_count': instance.haveCount,
      'meal': instance.meal.toJson(),
      'missing': instance.missing.map((e) => e.toJson()).toList(),
      'slots': instance.slots,
      'total_count': instance.totalCount,
    };
