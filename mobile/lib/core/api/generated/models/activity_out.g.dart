// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'activity_out.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ActivityOut _$ActivityOutFromJson(Map<String, dynamic> json) => ActivityOut(
  day: DateTime.parse(json['day'] as String),
  restingHr: (json['resting_hr'] as num?)?.toInt(),
  sleepMinutes: (json['sleep_minutes'] as num?)?.toInt(),
  source: json['source'] as String,
  status: ActivityOutStatus.fromJson(json['status'] as String),
  steps: (json['steps'] as num?)?.toInt(),
  updatedAt: DateTime.parse(json['updated_at'] as String),
);

Map<String, dynamic> _$ActivityOutToJson(ActivityOut instance) =>
    <String, dynamic>{
      'day': instance.day.toIso8601String(),
      'resting_hr': instance.restingHr,
      'sleep_minutes': instance.sleepMinutes,
      'source': instance.source,
      'status': instance.status.toJson(),
      'steps': instance.steps,
      'updated_at': instance.updatedAt.toIso8601String(),
    };
