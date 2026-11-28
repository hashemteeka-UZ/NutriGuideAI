// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'ai_consent_out.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AiConsentOut _$AiConsentOutFromJson(Map<String, dynamic> json) =>
    AiConsentOut(consentAt: DateTime.parse(json['consent_at'] as String));

Map<String, dynamic> _$AiConsentOutToJson(AiConsentOut instance) =>
    <String, dynamic>{'consent_at': instance.consentAt.toIso8601String()};
