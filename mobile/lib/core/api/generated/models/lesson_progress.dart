// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'lesson_progress.g.dart';

@JsonSerializable()
class LessonProgress {
  const LessonProgress({
    this.quizAnswer,
  });
  
  factory LessonProgress.fromJson(Map<String, Object?> json) => _$LessonProgressFromJson(json);
  
  @JsonKey(name: 'quiz_answer')
  final int? quizAnswer;

  Map<String, Object?> toJson() => _$LessonProgressToJson(this);
}
