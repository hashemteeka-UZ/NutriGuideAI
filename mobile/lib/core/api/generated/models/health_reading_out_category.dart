// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

@JsonEnum()
enum HealthReadingOutCategory {
  @JsonValue('BP_NORMAL')
  bpNormal('BP_NORMAL'),
  @JsonValue('BP_ELEVATED')
  bpElevated('BP_ELEVATED'),
  @JsonValue('BP_STAGE_1')
  bpStage1('BP_STAGE_1'),
  @JsonValue('BP_STAGE_2')
  bpStage2('BP_STAGE_2'),
  @JsonValue('BP_CRISIS')
  bpCrisis('BP_CRISIS'),
  @JsonValue('GLUCOSE_LOW')
  glucoseLow('GLUCOSE_LOW'),
  @JsonValue('GLUCOSE_BELOW_TARGET')
  glucoseBelowTarget('GLUCOSE_BELOW_TARGET'),
  @JsonValue('GLUCOSE_IN_TARGET')
  glucoseInTarget('GLUCOSE_IN_TARGET'),
  @JsonValue('GLUCOSE_ABOVE_TARGET')
  glucoseAboveTarget('GLUCOSE_ABOVE_TARGET'),
  @JsonValue('GLUCOSE_HIGH')
  glucoseHigh('GLUCOSE_HIGH'),

  /// Default value for all unparsed values, allows backward compatibility when adding new values on the backend.
  $unknown(null);

  const HealthReadingOutCategory(this.json);

  factory HealthReadingOutCategory.fromJson(String json) =>
      values.firstWhere((e) => e.json == json, orElse: () => $unknown);

  final String? json;
  String toJson() {
    final value = json;
    if (value == null) {
      throw StateError(
        'Cannot convert enum value with null JSON representation to String. '
        'This usually happens for \$unknown or @JsonValue(null) entries.',
      );
    }
    return value as String;
  }

  @override
  String toString() => json?.toString() ?? super.toString();

  /// Returns all defined enum values excluding the $unknown value.
  static List<HealthReadingOutCategory> get $valuesDefined =>
      values.where((value) => value != $unknown).toList();
}
