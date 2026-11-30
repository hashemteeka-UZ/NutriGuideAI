// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'group_mean_out.dart';

part 'sodium_blood_pressure_out.g.dart';

@JsonSerializable()
class SodiumBloodPressureOut {
  const SodiumBloodPressureOut({
    required this.overLimit,
    required this.sodiumLimitMg,
    required this.withinLimit,
  });

  factory SodiumBloodPressureOut.fromJson(Map<String, Object?> json) =>
      _$SodiumBloodPressureOutFromJson(json);

  @JsonKey(name: 'over_limit')
  final GroupMeanOut overLimit;
  @JsonKey(name: 'sodium_limit_mg')
  final num sodiumLimitMg;
  @JsonKey(name: 'within_limit')
  final GroupMeanOut withinLimit;

  Map<String, Object?> toJson() => _$SodiumBloodPressureOutToJson(this);
}
