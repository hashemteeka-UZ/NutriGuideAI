// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'chat_in.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ChatIn _$ChatInFromJson(Map<String, dynamic> json) => ChatIn(
  messages: (json['messages'] as List<dynamic>)
      .map((e) => ChatMessageIn.fromJson(e as Map<String, dynamic>))
      .toList(),
  locale: json['locale'] as String? ?? 'ar',
);

Map<String, dynamic> _$ChatInToJson(ChatIn instance) => <String, dynamic>{
  'locale': instance.locale,
  'messages': instance.messages.map((e) => e.toJson()).toList(),
};
