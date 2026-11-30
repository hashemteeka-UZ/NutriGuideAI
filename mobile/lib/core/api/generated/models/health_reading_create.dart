// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'health_reading_create_glucose_context.dart';
import 'health_reading_create_kind.dart';
import 'health_reading_create_source.dart';

part 'health_reading_create.g.dart';

@JsonSerializable()
class HealthReadingCreate {
  const HealthReadingCreate({
    required this.clientUuid,
    required this.kind,
    required this.measuredAt,
    required this.updatedAt,
    this.source = HealthReadingCreateSource.manual,
    this.deviceName,
    this.diastolic,
    this.externalId,
    this.glucoseContext,
    this.glucoseMgdl,
    this.note,
    this.pulse,
    this.systolic,
  });

  factory HealthReadingCreate.fromJson(Map<String, Object?> json) =>
      _$HealthReadingCreateFromJson(json);

  @JsonKey(name: 'client_uuid')
  final String clientUuid;
  @JsonKey(name: 'device_name')
  final String? deviceName;
  final int? diastolic;
  @JsonKey(name: 'external_id')
  final String? externalId;
  @JsonKey(name: 'glucose_context')
  final HealthReadingCreateGlucoseContext? glucoseContext;
  @JsonKey(name: 'glucose_mgdl')
  final int? glucoseMgdl;
  final HealthReadingCreateKind kind;
  @JsonKey(name: 'measured_at')
  final DateTime measuredAt;
  final String? note;
  final int? pulse;
  final HealthReadingCreateSource source;
  final int? systolic;
  @JsonKey(name: 'updated_at')
  final DateTime updatedAt;

  Map<String, Object?> toJson() => _$HealthReadingCreateToJson(this);
}
