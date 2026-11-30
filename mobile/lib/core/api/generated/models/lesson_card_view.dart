// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'lesson_card_view.g.dart';

@JsonSerializable()
class LessonCardView {
  const LessonCardView({
    required this.icon,
    required this.text,
  });
  
  factory LessonCardView.fromJson(Map<String, Object?> json) => _$LessonCardViewFromJson(json);
  
  final String icon;
  final String text;

  Map<String, Object?> toJson() => _$LessonCardViewToJson(this);
}
