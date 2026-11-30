// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'lesson_quiz_view.g.dart';

/// The answer is sent so the app can explain at once; nothing depends on hiding it.
@JsonSerializable()
class LessonQuizView {
  const LessonQuizView({
    required this.correct,
    required this.explain,
    required this.options,
    required this.question,
  });

  factory LessonQuizView.fromJson(Map<String, Object?> json) =>
      _$LessonQuizViewFromJson(json);

  final int correct;
  final String explain;
  final List<String> options;
  final String question;

  Map<String, Object?> toJson() => _$LessonQuizViewToJson(this);
}
