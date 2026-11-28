// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'evaluation_reason.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

EvaluationReason _$EvaluationReasonFromJson(Map<String, dynamic> json) =>
    EvaluationReason(
      code: json['code'] as String,
      level: EvaluationReasonLevel.fromJson(json['level'] as String),
      nutrient: EvaluationReasonNutrient.fromJson(json['nutrient'] as String),
      per100: json['per100'] as num,
      condition: json['condition'] as String?,
      perPortion: json['per_portion'] as num?,
      basis: json['basis'] == null
          ? EvaluationReasonBasis.per100
          : EvaluationReasonBasis.fromJson(json['basis'] as String),
    );

Map<String, dynamic> _$EvaluationReasonToJson(EvaluationReason instance) =>
    <String, dynamic>{
      'basis': instance.basis.toJson(),
      'code': instance.code,
      'condition': instance.condition,
      'level': instance.level.toJson(),
      'nutrient': instance.nutrient.toJson(),
      'per100': instance.per100,
      'per_portion': instance.perPortion,
    };
