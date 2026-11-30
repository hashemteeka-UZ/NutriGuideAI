// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'feedback_in_rating.dart';

part 'feedback_in.g.dart';

@JsonSerializable()
class FeedbackIn {
  const FeedbackIn({
    required this.messageId,
    required this.rating,
    this.reason,
  });

  factory FeedbackIn.fromJson(Map<String, Object?> json) =>
      _$FeedbackInFromJson(json);

  @JsonKey(name: 'message_id')
  final String messageId;
  final FeedbackInRating rating;
  final String? reason;

  Map<String, Object?> toJson() => _$FeedbackInToJson(this);
}
