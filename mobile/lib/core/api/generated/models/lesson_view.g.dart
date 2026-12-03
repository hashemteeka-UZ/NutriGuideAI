// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'lesson_view.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

LessonView _$LessonViewFromJson(Map<String, dynamic> json) => LessonView(
  cards: (json['cards'] as List<dynamic>)
      .map((e) => LessonCardView.fromJson(e as Map<String, dynamic>))
      .toList(),
  completed: json['completed'] as bool,
  id: json['id'] as String,
  quiz: LessonQuizView.fromJson(json['quiz'] as Map<String, dynamic>),
  sourceName: json['source_name'] as String,
  sourceUrl: json['source_url'] as String,
  status: json['status'] as String,
  takeaway: json['takeaway'] as String,
  task: LessonTaskView.fromJson(json['task'] as Map<String, dynamic>),
  title: json['title'] as String,
  track: LessonViewTrack.fromJson(json['track'] as String),
  quizCorrect: json['quiz_correct'] as bool?,
);

Map<String, dynamic> _$LessonViewToJson(LessonView instance) =>
    <String, dynamic>{
      'cards': instance.cards.map((e) => e.toJson()).toList(),
      'completed': instance.completed,
      'id': instance.id,
      'quiz': instance.quiz.toJson(),
      'quiz_correct': instance.quizCorrect,
      'source_name': instance.sourceName,
      'source_url': instance.sourceUrl,
      'status': instance.status,
      'takeaway': instance.takeaway,
      'task': instance.task.toJson(),
      'title': instance.title,
      'track': instance.track.toJson(),
    };
