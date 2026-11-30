// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'lesson_task_view.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

LessonTaskView _$LessonTaskViewFromJson(Map<String, dynamic> json) =>
    LessonTaskView(
      done: json['done'] as bool,
      type: LessonTaskViewType.fromJson(json['type'] as String),
      maxMg: (json['max_mg'] as num?)?.toInt(),
    );

Map<String, dynamic> _$LessonTaskViewToJson(LessonTaskView instance) =>
    <String, dynamic>{
      'done': instance.done,
      'max_mg': instance.maxMg,
      'type': instance.type.toJson(),
    };
