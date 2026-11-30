// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'lesson_card_view.dart';
import 'lesson_quiz_view.dart';
import 'lesson_task_view.dart';
import 'lesson_view_track.dart';

part 'lesson_view.g.dart';

@JsonSerializable()
class LessonView {
  const LessonView({
    required this.cards,
    required this.completed,
    required this.id,
    required this.quiz,
    required this.sourceName,
    required this.sourceUrl,
    required this.status,
    required this.takeaway,
    required this.task,
    required this.title,
    required this.track,
    this.quizCorrect,
  });

  factory LessonView.fromJson(Map<String, Object?> json) =>
      _$LessonViewFromJson(json);

  final List<LessonCardView> cards;
  final bool completed;
  final String id;
  final LessonQuizView quiz;
  @JsonKey(name: 'quiz_correct')
  final bool? quizCorrect;
  @JsonKey(name: 'source_name')
  final String sourceName;
  @JsonKey(name: 'source_url')
  final String sourceUrl;
  final String status;
  final String takeaway;
  final LessonTaskView task;
  final String title;
  final LessonViewTrack track;

  Map<String, Object?> toJson() => _$LessonViewToJson(this);
}
