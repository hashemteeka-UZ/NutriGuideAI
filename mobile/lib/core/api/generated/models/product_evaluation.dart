// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'evaluation_reason.dart';
import 'product_evaluation_criteria.dart';
import 'product_evaluation_grade.dart';
import 'product_evaluation_grade_capped_by.dart';
import 'traffic_light_basis.dart';
import 'traffic_lights.dart';

part 'product_evaluation.g.dart';

@JsonSerializable()
class ProductEvaluation {
  const ProductEvaluation({
    required this.allergenConflicts,
    required this.lights,
    required this.reasons,
    this.grade,
    this.gradeCappedBy,
    this.gradeReason,
    this.lightBasis,
    this.score,
    this.criteria = ProductEvaluationCriteria.food,
  });

  factory ProductEvaluation.fromJson(Map<String, Object?> json) =>
      _$ProductEvaluationFromJson(json);

  @JsonKey(name: 'allergen_conflicts')
  final List<String> allergenConflicts;
  final ProductEvaluationCriteria criteria;
  final ProductEvaluationGrade? grade;
  @JsonKey(name: 'grade_capped_by')
  final ProductEvaluationGradeCappedBy? gradeCappedBy;
  @JsonKey(name: 'grade_reason')
  final String? gradeReason;
  @JsonKey(name: 'light_basis')
  final TrafficLightBasis? lightBasis;
  final TrafficLights lights;
  final List<EvaluationReason> reasons;
  final num? score;

  Map<String, Object?> toJson() => _$ProductEvaluationToJson(this);
}
