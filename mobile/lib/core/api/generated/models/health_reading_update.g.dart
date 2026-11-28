// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'health_reading_update.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

HealthReadingUpdate _$HealthReadingUpdateFromJson(Map<String, dynamic> json) =>
    HealthReadingUpdate(
      kind: HealthReadingUpdateKind.fromJson(json['kind'] as String),
      measuredAt: DateTime.parse(json['measured_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      source: json['source'] == null
          ? HealthReadingUpdateSource.manual
          : HealthReadingUpdateSource.fromJson(json['source'] as String),
      deviceName: json['device_name'] as String?,
      diastolic: (json['diastolic'] as num?)?.toInt(),
      externalId: json['external_id'] as String?,
      glucoseContext: json['glucose_context'] == null
          ? null
          : HealthReadingUpdateGlucoseContext.fromJson(
              json['glucose_context'] as String,
            ),
      glucoseMgdl: (json['glucose_mgdl'] as num?)?.toInt(),
      note: json['note'] as String?,
      pulse: (json['pulse'] as num?)?.toInt(),
      systolic: (json['systolic'] as num?)?.toInt(),
    );

Map<String, dynamic> _$HealthReadingUpdateToJson(
  HealthReadingUpdate instance,
) => <String, dynamic>{
  'device_name': instance.deviceName,
  'diastolic': instance.diastolic,
  'external_id': instance.externalId,
  'glucose_context': instance.glucoseContext?.toJson(),
  'glucose_mgdl': instance.glucoseMgdl,
  'kind': instance.kind.toJson(),
  'measured_at': instance.measuredAt.toIso8601String(),
  'note': instance.note,
  'pulse': instance.pulse,
  'source': instance.source.toJson(),
  'systolic': instance.systolic,
  'updated_at': instance.updatedAt.toIso8601String(),
};
