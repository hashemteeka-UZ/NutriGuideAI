// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'health_reading_create.dart';

part 'sync_reading_create.g.dart';

@JsonSerializable()
class SyncReadingCreate {
  const SyncReadingCreate({
    required this.op,
    required this.opId,
    required this.reading,
  });

  factory SyncReadingCreate.fromJson(Map<String, Object?> json) =>
      _$SyncReadingCreateFromJson(json);

  final String op;
  @JsonKey(name: 'op_id')
  final String opId;
  final HealthReadingCreate reading;

  Map<String, Object?> toJson() => _$SyncReadingCreateToJson(this);
}
