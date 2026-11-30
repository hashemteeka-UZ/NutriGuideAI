// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'lesson_task_view_type.dart';

part 'lesson_task_view.g.dart';

@JsonSerializable()
class LessonTaskView {
  const LessonTaskView({
    required this.done,
    required this.type,
    this.maxMg,
  });
  
  factory LessonTaskView.fromJson(Map<String, Object?> json) => _$LessonTaskViewFromJson(json);
  
  final bool done;
  @JsonKey(name: 'max_mg')
  final int? maxMg;
  final LessonTaskViewType type;

  Map<String, Object?> toJson() => _$LessonTaskViewToJson(this);
}
