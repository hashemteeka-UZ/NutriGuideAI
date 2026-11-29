// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'activity_put.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ActivityPut _$ActivityPutFromJson(Map<String, dynamic> json) => ActivityPut(
  updatedAt: DateTime.parse(json['updated_at'] as String),
  source: json['source'] as String? ?? 'HEALTH_CONNECT',
  restingHr: (json['resting_hr'] as num?)?.toInt(),
  sleepMinutes: (json['sleep_minutes'] as num?)?.toInt(),
  steps: (json['steps'] as num?)?.toInt(),
);

Map<String, dynamic> _$ActivityPutToJson(ActivityPut instance) =>
    <String, dynamic>{
      'resting_hr': instance.restingHr,
      'sleep_minutes': instance.sleepMinutes,
      'source': instance.source,
      'steps': instance.steps,
      'updated_at': instance.updatedAt.toIso8601String(),
    };
