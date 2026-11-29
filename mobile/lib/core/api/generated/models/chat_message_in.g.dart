// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'chat_message_in.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ChatMessageIn _$ChatMessageInFromJson(Map<String, dynamic> json) =>
    ChatMessageIn(
      role: ChatMessageInRole.fromJson(json['role'] as String),
      text: json['text'] as String,
    );

Map<String, dynamic> _$ChatMessageInToJson(ChatMessageIn instance) =>
    <String, dynamic>{'role': instance.role.toJson(), 'text': instance.text};
