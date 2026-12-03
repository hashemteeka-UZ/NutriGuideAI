// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sync_activity_put.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SyncActivityPut _$SyncActivityPutFromJson(Map<String, dynamic> json) =>
    SyncActivityPut(
      day: DateTime.parse(json['day'] as String),
      op: json['op'] as String,
      opId: json['op_id'] as String,
      updatedAt: DateTime.parse(json['updated_at'] as String),
      restingHr: (json['resting_hr'] as num?)?.toInt(),
      sleepMinutes: (json['sleep_minutes'] as num?)?.toInt(),
      steps: (json['steps'] as num?)?.toInt(),
    );

Map<String, dynamic> _$SyncActivityPutToJson(SyncActivityPut instance) =>
    <String, dynamic>{
      'day': instance.day.toIso8601String(),
      'op': instance.op,
      'op_id': instance.opId,
      'resting_hr': instance.restingHr,
      'sleep_minutes': instance.sleepMinutes,
      'steps': instance.steps,
      'updated_at': instance.updatedAt.toIso8601String(),
    };
