// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'lesson_today_reason.dart';
import 'lesson_view.dart';

part 'lesson_today.g.dart';

/// ALL_DONE has no lesson. TODAY means the same lesson was already picked today.
@JsonSerializable()
class LessonToday {
  const LessonToday({
    required this.day,
    required this.reason,
    this.lesson,
  });
  
  factory LessonToday.fromJson(Map<String, Object?> json) => _$LessonTodayFromJson(json);
  
  final DateTime day;
  final LessonView? lesson;
  final LessonTodayReason reason;

  Map<String, Object?> toJson() => _$LessonTodayToJson(this);
}
