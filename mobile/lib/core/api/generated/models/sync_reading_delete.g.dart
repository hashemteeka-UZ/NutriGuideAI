// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sync_reading_delete.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SyncReadingDelete _$SyncReadingDeleteFromJson(Map<String, dynamic> json) =>
    SyncReadingDelete(
      clientUuid: json['client_uuid'] as String,
      op: json['op'] as String,
      opId: json['op_id'] as String,
    );

Map<String, dynamic> _$SyncReadingDeleteToJson(SyncReadingDelete instance) =>
    <String, dynamic>{
      'client_uuid': instance.clientUuid,
      'op': instance.op,
      'op_id': instance.opId,
    };
