// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'lesson_quiz_view.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

LessonQuizView _$LessonQuizViewFromJson(Map<String, dynamic> json) =>
    LessonQuizView(
      correct: (json['correct'] as num).toInt(),
      explain: json['explain'] as String,
      options: (json['options'] as List<dynamic>)
          .map((e) => e as String)
          .toList(),
      question: json['question'] as String,
    );

Map<String, dynamic> _$LessonQuizViewToJson(LessonQuizView instance) =>
    <String, dynamic>{
      'correct': instance.correct,
      'explain': instance.explain,
      'options': instance.options,
      'question': instance.question,
    };
