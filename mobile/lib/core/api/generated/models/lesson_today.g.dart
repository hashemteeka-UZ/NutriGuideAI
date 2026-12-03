// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'lesson_today.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

LessonToday _$LessonTodayFromJson(Map<String, dynamic> json) => LessonToday(
  day: DateTime.parse(json['day'] as String),
  reason: LessonTodayReason.fromJson(json['reason'] as String),
  lesson: json['lesson'] == null
      ? null
      : LessonView.fromJson(json['lesson'] as Map<String, dynamic>),
);

Map<String, dynamic> _$LessonTodayToJson(LessonToday instance) =>
    <String, dynamic>{
      'day': instance.day.toIso8601String(),
      'lesson': instance.lesson?.toJson(),
      'reason': instance.reason.toJson(),
    };
