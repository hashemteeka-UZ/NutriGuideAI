// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'sync_reading_delete.g.dart';

@JsonSerializable()
class SyncReadingDelete {
  const SyncReadingDelete({
    required this.clientUuid,
    required this.op,
    required this.opId,
  });

  factory SyncReadingDelete.fromJson(Map<String, Object?> json) =>
      _$SyncReadingDeleteFromJson(json);

  @JsonKey(name: 'client_uuid')
  final String clientUuid;
  final String op;
  @JsonKey(name: 'op_id')
  final String opId;

  Map<String, Object?> toJson() => _$SyncReadingDeleteToJson(this);
}
