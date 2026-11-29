// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'product_evaluation.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ProductEvaluation _$ProductEvaluationFromJson(Map<String, dynamic> json) =>
    ProductEvaluation(
      allergenConflicts: (json['allergen_conflicts'] as List<dynamic>)
          .map((e) => e as String)
          .toList(),
      lights: TrafficLights.fromJson(json['lights'] as Map<String, dynamic>),
      reasons: (json['reasons'] as List<dynamic>)
          .map((e) => EvaluationReason.fromJson(e as Map<String, dynamic>))
          .toList(),
      grade: json['grade'] == null
          ? null
          : ProductEvaluationGrade.fromJson(json['grade'] as String),
      gradeCappedBy: json['grade_capped_by'] == null
          ? null
          : ProductEvaluationGradeCappedBy.fromJson(
              json['grade_capped_by'] as String,
            ),
      gradeReason: json['grade_reason'] as String?,
      lightBasis: json['light_basis'] == null
          ? null
          : TrafficLightBasis.fromJson(
              json['light_basis'] as Map<String, dynamic>,
            ),
      score: json['score'] as num?,
      criteria: json['criteria'] == null
          ? ProductEvaluationCriteria.food
          : ProductEvaluationCriteria.fromJson(json['criteria'] as String),
    );

Map<String, dynamic> _$ProductEvaluationToJson(ProductEvaluation instance) =>
    <String, dynamic>{
      'allergen_conflicts': instance.allergenConflicts,
      'criteria': instance.criteria.toJson(),
      'grade': instance.grade?.toJson(),
      'grade_capped_by': instance.gradeCappedBy?.toJson(),
      'grade_reason': instance.gradeReason,
      'light_basis': instance.lightBasis?.toJson(),
      'lights': instance.lights.toJson(),
      'reasons': instance.reasons.map((e) => e.toJson()).toList(),
      'score': instance.score,
    };
