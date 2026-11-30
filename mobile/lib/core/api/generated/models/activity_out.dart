// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'activity_out_status.dart';

part 'activity_out.g.dart';

@JsonSerializable()
class ActivityOut {
  const ActivityOut({
    required this.day,
    required this.restingHr,
    required this.sleepMinutes,
    required this.source,
    required this.status,
    required this.steps,
    required this.updatedAt,
  });

  factory ActivityOut.fromJson(Map<String, Object?> json) =>
      _$ActivityOutFromJson(json);

  final DateTime day;
  @JsonKey(name: 'resting_hr')
  final int? restingHr;
  @JsonKey(name: 'sleep_minutes')
  final int? sleepMinutes;
  final String source;
  final ActivityOutStatus status;
  final int? steps;
  @JsonKey(name: 'updated_at')
  final DateTime updatedAt;

  Map<String, Object?> toJson() => _$ActivityOutToJson(this);
}
