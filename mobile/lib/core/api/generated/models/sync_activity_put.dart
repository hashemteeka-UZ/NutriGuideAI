// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'sync_activity_put.g.dart';

@JsonSerializable()
class SyncActivityPut {
  const SyncActivityPut({
    required this.day,
    required this.op,
    required this.opId,
    required this.updatedAt,
    this.restingHr,
    this.sleepMinutes,
    this.steps,
  });

  factory SyncActivityPut.fromJson(Map<String, Object?> json) =>
      _$SyncActivityPutFromJson(json);

  final DateTime day;
  final String op;
  @JsonKey(name: 'op_id')
  final String opId;
  @JsonKey(name: 'resting_hr')
  final int? restingHr;
  @JsonKey(name: 'sleep_minutes')
  final int? sleepMinutes;
  final int? steps;
  @JsonKey(name: 'updated_at')
  final DateTime updatedAt;

  Map<String, Object?> toJson() => _$SyncActivityPutToJson(this);
}
