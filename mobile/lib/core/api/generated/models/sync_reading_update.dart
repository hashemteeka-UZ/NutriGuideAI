// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'health_reading_update.dart';

part 'sync_reading_update.g.dart';

@JsonSerializable()
class SyncReadingUpdate {
  const SyncReadingUpdate({
    required this.clientUuid,
    required this.op,
    required this.opId,
    required this.reading,
  });

  factory SyncReadingUpdate.fromJson(Map<String, Object?> json) =>
      _$SyncReadingUpdateFromJson(json);

  @JsonKey(name: 'client_uuid')
  final String clientUuid;
  final String op;
  @JsonKey(name: 'op_id')
  final String opId;
  final HealthReadingUpdate reading;

  Map<String, Object?> toJson() => _$SyncReadingUpdateToJson(this);
}
