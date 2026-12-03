// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'chat_message_in.dart';

part 'chat_in.g.dart';

@JsonSerializable()
class ChatIn {
  const ChatIn({
    required this.messages,
    this.locale = 'ar',
  });
  
  factory ChatIn.fromJson(Map<String, Object?> json) => _$ChatInFromJson(json);
  
  final String locale;
  final List<ChatMessageIn> messages;

  Map<String, Object?> toJson() => _$ChatInToJson(this);
}
