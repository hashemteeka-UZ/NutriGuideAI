// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'safety_verdict.g.dart';

/// Layer 1 rules for this plate or catalog meal. `codes` is empty when it passes.
@JsonSerializable()
class SafetyVerdict {
  const SafetyVerdict({
    required this.codes,
    required this.eligible,
  });
  
  factory SafetyVerdict.fromJson(Map<String, Object?> json) => _$SafetyVerdictFromJson(json);
  
  final List<String> codes;
  final bool eligible;

  Map<String, Object?> toJson() => _$SafetyVerdictToJson(this);
}
