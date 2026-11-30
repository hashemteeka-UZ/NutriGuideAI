// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'health_reading_update_glucose_context.dart';
import 'health_reading_update_kind.dart';
import 'health_reading_update_source.dart';

part 'health_reading_update.g.dart';

/// The full new values. kind, source and external_id must equal the stored ones.
@JsonSerializable()
class HealthReadingUpdate {
  const HealthReadingUpdate({
    required this.kind,
    required this.measuredAt,
    required this.updatedAt,
    this.source = HealthReadingUpdateSource.manual,
    this.deviceName,
    this.diastolic,
    this.externalId,
    this.glucoseContext,
    this.glucoseMgdl,
    this.note,
    this.pulse,
    this.systolic,
  });

  factory HealthReadingUpdate.fromJson(Map<String, Object?> json) =>
      _$HealthReadingUpdateFromJson(json);

  @JsonKey(name: 'device_name')
  final String? deviceName;
  final int? diastolic;
  @JsonKey(name: 'external_id')
  final String? externalId;
  @JsonKey(name: 'glucose_context')
  final HealthReadingUpdateGlucoseContext? glucoseContext;
  @JsonKey(name: 'glucose_mgdl')
  final int? glucoseMgdl;
  final HealthReadingUpdateKind kind;
  @JsonKey(name: 'measured_at')
  final DateTime measuredAt;
  final String? note;
  final int? pulse;
  final HealthReadingUpdateSource source;
  final int? systolic;
  @JsonKey(name: 'updated_at')
  final DateTime updatedAt;

  Map<String, Object?> toJson() => _$HealthReadingUpdateToJson(this);
}
