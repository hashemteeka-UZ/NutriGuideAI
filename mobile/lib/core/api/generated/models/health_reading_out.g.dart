// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'health_reading_out.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

HealthReadingOut _$HealthReadingOutFromJson(Map<String, dynamic> json) =>
    HealthReadingOut(
      category: HealthReadingOutCategory.fromJson(json['category'] as String),
      clientUuid: json['client_uuid'] as String,
      kind: HealthReadingOutKind.fromJson(json['kind'] as String),
      measuredAt: DateTime.parse(json['measured_at'] as String),
      source: HealthReadingOutSource.fromJson(json['source'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      urgent: json['urgent'] as bool,
      deviceName: json['device_name'] as String?,
      diastolic: (json['diastolic'] as num?)?.toInt(),
      externalId: json['external_id'] as String?,
      glucoseContext: json['glucose_context'] == null
          ? null
          : HealthReadingOutGlucoseContext.fromJson(
              json['glucose_context'] as String,
            ),
      glucoseMgdl: (json['glucose_mgdl'] as num?)?.toInt(),
      note: json['note'] as String?,
      pulse: (json['pulse'] as num?)?.toInt(),
      status: json['status'] == null
          ? null
          : HealthReadingOutStatus.fromJson(json['status'] as String),
      systolic: (json['systolic'] as num?)?.toInt(),
    );

Map<String, dynamic> _$HealthReadingOutToJson(HealthReadingOut instance) =>
    <String, dynamic>{
      'category': instance.category.toJson(),
      'client_uuid': instance.clientUuid,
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
      'status': instance.status?.toJson(),
      'systolic': instance.systolic,
      'updated_at': instance.updatedAt.toIso8601String(),
      'urgent': instance.urgent,
    };
