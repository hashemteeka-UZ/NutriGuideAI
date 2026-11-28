// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'ai_status_out.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AiStatusOut _$AiStatusOutFromJson(Map<String, dynamic> json) => AiStatusOut(
  ageOk: json['age_ok'] as bool,
  chat: AiQuota.fromJson(json['chat'] as Map<String, dynamic>),
  enabled: json['enabled'] as bool,
  resetsAt: DateTime.parse(json['resets_at'] as String),
  vision: AiQuota.fromJson(json['vision'] as Map<String, dynamic>),
  consentAt: json['consent_at'] == null
      ? null
      : DateTime.parse(json['consent_at'] as String),
);

Map<String, dynamic> _$AiStatusOutToJson(AiStatusOut instance) =>
    <String, dynamic>{
      'age_ok': instance.ageOk,
      'chat': instance.chat.toJson(),
      'consent_at': instance.consentAt?.toIso8601String(),
      'enabled': instance.enabled,
      'resets_at': instance.resetsAt.toIso8601String(),
      'vision': instance.vision.toJson(),
    };
