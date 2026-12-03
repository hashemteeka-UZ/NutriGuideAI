// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'ai_quota.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AiQuota _$AiQuotaFromJson(Map<String, dynamic> json) => AiQuota(
  limit: (json['limit'] as num).toInt(),
  remaining: (json['remaining'] as num).toInt(),
);

Map<String, dynamic> _$AiQuotaToJson(AiQuota instance) => <String, dynamic>{
  'limit': instance.limit,
  'remaining': instance.remaining,
};
