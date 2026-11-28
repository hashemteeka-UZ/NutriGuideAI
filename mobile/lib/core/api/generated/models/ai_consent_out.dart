// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'ai_consent_out.g.dart';

@JsonSerializable()
class AiConsentOut {
  const AiConsentOut({
    required this.consentAt,
  });
  
  factory AiConsentOut.fromJson(Map<String, Object?> json) => _$AiConsentOutFromJson(json);
  
  @JsonKey(name: 'consent_at')
  final DateTime consentAt;

  Map<String, Object?> toJson() => _$AiConsentOutToJson(this);
}
