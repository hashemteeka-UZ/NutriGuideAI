// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

@JsonEnum()
enum HealthReadingUpdateGlucoseContext {
  @JsonValue('FASTING')
  fasting('FASTING'),
  @JsonValue('BEFORE_MEAL')
  beforeMeal('BEFORE_MEAL'),
  @JsonValue('AFTER_MEAL_2H')
  afterMeal2h('AFTER_MEAL_2H'),
  @JsonValue('RANDOM')
  random('RANDOM'),

  /// Default value for all unparsed values, allows backward compatibility when adding new values on the backend.
  $unknown(null);

  const HealthReadingUpdateGlucoseContext(this.json);

  factory HealthReadingUpdateGlucoseContext.fromJson(String json) =>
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
  static List<HealthReadingUpdateGlucoseContext> get $valuesDefined =>
      values.where((value) => value != $unknown).toList();
}
