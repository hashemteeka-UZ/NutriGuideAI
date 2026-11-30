// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'ai_quota.dart';

part 'ai_status_out.g.dart';

/// `enabled` is false when the server has AI turned off or no Gemini key.
@JsonSerializable()
class AiStatusOut {
  const AiStatusOut({
    required this.ageOk,
    required this.chat,
    required this.enabled,
    required this.resetsAt,
    required this.vision,
    this.consentAt,
  });

  factory AiStatusOut.fromJson(Map<String, Object?> json) =>
      _$AiStatusOutFromJson(json);

  @JsonKey(name: 'age_ok')
  final bool ageOk;
  final AiQuota chat;
  @JsonKey(name: 'consent_at')
  final DateTime? consentAt;
  final bool enabled;
  @JsonKey(name: 'resets_at')
  final DateTime resetsAt;
  final AiQuota vision;

  Map<String, Object?> toJson() => _$AiStatusOutToJson(this);
}
