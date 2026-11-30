// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'evaluation_reason_basis.dart';
import 'evaluation_reason_level.dart';
import 'evaluation_reason_nutrient.dart';

part 'evaluation_reason.g.dart';

/// `code` is a text key the app translates; `condition` names why it weighs more.
@JsonSerializable()
class EvaluationReason {
  const EvaluationReason({
    required this.code,
    required this.level,
    required this.nutrient,
    required this.per100,
    this.condition,
    this.perPortion,
    this.basis = EvaluationReasonBasis.per100,
  });

  factory EvaluationReason.fromJson(Map<String, Object?> json) =>
      _$EvaluationReasonFromJson(json);

  final EvaluationReasonBasis basis;
  final String code;
  final String? condition;
  final EvaluationReasonLevel level;
  final EvaluationReasonNutrient nutrient;
  final num per100;
  @JsonKey(name: 'per_portion')
  final num? perPortion;

  Map<String, Object?> toJson() => _$EvaluationReasonToJson(this);
}
