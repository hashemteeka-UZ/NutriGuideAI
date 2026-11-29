// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'weight_update.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

WeightUpdate _$WeightUpdateFromJson(Map<String, dynamic> json) => WeightUpdate(
  updatedAt: DateTime.parse(json['updated_at'] as String),
  weightKg: json['weight_kg'] as num,
  source: json['source'] == null
      ? WeightUpdateSource.manual
      : WeightUpdateSource.fromJson(json['source'] as String),
  deviceName: json['device_name'] as String?,
  externalId: json['external_id'] as String?,
);

Map<String, dynamic> _$WeightUpdateToJson(WeightUpdate instance) =>
    <String, dynamic>{
      'device_name': instance.deviceName,
      'external_id': instance.externalId,
      'source': instance.source.toJson(),
      'updated_at': instance.updatedAt.toIso8601String(),
      'weight_kg': instance.weightKg,
    };
