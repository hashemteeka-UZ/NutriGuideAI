// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sync_reading_update.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SyncReadingUpdate _$SyncReadingUpdateFromJson(Map<String, dynamic> json) =>
    SyncReadingUpdate(
      clientUuid: json['client_uuid'] as String,
      op: json['op'] as String,
      opId: json['op_id'] as String,
      reading: HealthReadingUpdate.fromJson(
        json['reading'] as Map<String, dynamic>,
      ),
    );

Map<String, dynamic> _$SyncReadingUpdateToJson(SyncReadingUpdate instance) =>
    <String, dynamic>{
      'client_uuid': instance.clientUuid,
      'op': instance.op,
      'op_id': instance.opId,
      'reading': instance.reading.toJson(),
    };
