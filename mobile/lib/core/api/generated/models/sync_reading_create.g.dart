// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sync_reading_create.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SyncReadingCreate _$SyncReadingCreateFromJson(Map<String, dynamic> json) =>
    SyncReadingCreate(
      op: json['op'] as String,
      opId: json['op_id'] as String,
      reading: HealthReadingCreate.fromJson(
        json['reading'] as Map<String, dynamic>,
      ),
    );

Map<String, dynamic> _$SyncReadingCreateToJson(SyncReadingCreate instance) =>
    <String, dynamic>{
      'op': instance.op,
      'op_id': instance.opId,
      'reading': instance.reading.toJson(),
    };
