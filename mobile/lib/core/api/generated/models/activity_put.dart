// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'activity_put.g.dart';

/// Replace that day's totals. Null leaves a metric unknown, not zero.
@JsonSerializable()
class ActivityPut {
  const ActivityPut({
    required this.updatedAt,
    this.source = 'HEALTH_CONNECT',
    this.restingHr,
    this.sleepMinutes,
    this.steps,
  });

  factory ActivityPut.fromJson(Map<String, Object?> json) =>
      _$ActivityPutFromJson(json);

  @JsonKey(name: 'resting_hr')
  final int? restingHr;
  @JsonKey(name: 'sleep_minutes')
  final int? sleepMinutes;
  final String source;
  final int? steps;
  @JsonKey(name: 'updated_at')
  final DateTime updatedAt;

  Map<String, Object?> toJson() => _$ActivityPutToJson(this);
}
