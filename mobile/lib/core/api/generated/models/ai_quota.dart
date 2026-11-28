// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'ai_quota.g.dart';

@JsonSerializable()
class AiQuota {
  const AiQuota({
    required this.limit,
    required this.remaining,
  });
  
  factory AiQuota.fromJson(Map<String, Object?> json) => _$AiQuotaFromJson(json);
  
  final int limit;
  final int remaining;

  Map<String, Object?> toJson() => _$AiQuotaToJson(this);
}
