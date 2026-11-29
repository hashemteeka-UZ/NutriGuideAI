// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'feedback_in.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

FeedbackIn _$FeedbackInFromJson(Map<String, dynamic> json) => FeedbackIn(
  messageId: json['message_id'] as String,
  rating: FeedbackInRating.fromJson(json['rating'] as String),
  reason: json['reason'] as String?,
);

Map<String, dynamic> _$FeedbackInToJson(FeedbackIn instance) =>
    <String, dynamic>{
      'message_id': instance.messageId,
      'rating': instance.rating.toJson(),
      'reason': instance.reason,
    };
