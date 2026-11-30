// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'health_reading_out_category.dart';
import 'health_reading_out_glucose_context.dart';
import 'health_reading_out_kind.dart';
import 'health_reading_out_source.dart';
import 'health_reading_out_status.dart';

part 'health_reading_out.g.dart';

@JsonSerializable()
class HealthReadingOut {
  const HealthReadingOut({
    required this.category,
    required this.clientUuid,
    required this.kind,
    required this.measuredAt,
    required this.source,
    required this.updatedAt,
    required this.urgent,
    this.deviceName,
    this.diastolic,
    this.externalId,
    this.glucoseContext,
    this.glucoseMgdl,
    this.note,
    this.pulse,
    this.status,
    this.systolic,
  });

  factory HealthReadingOut.fromJson(Map<String, Object?> json) =>
      _$HealthReadingOutFromJson(json);

  final HealthReadingOutCategory category;
  @JsonKey(name: 'client_uuid')
  final String clientUuid;
  @JsonKey(name: 'device_name')
  final String? deviceName;
  final int? diastolic;
  @JsonKey(name: 'external_id')
  final String? externalId;
  @JsonKey(name: 'glucose_context')
  final HealthReadingOutGlucoseContext? glucoseContext;
  @JsonKey(name: 'glucose_mgdl')
  final int? glucoseMgdl;
  final HealthReadingOutKind kind;
  @JsonKey(name: 'measured_at')
  final DateTime measuredAt;
  final String? note;
  final int? pulse;
  final HealthReadingOutSource source;
  final HealthReadingOutStatus? status;
  final int? systolic;
  @JsonKey(name: 'updated_at')
  final DateTime updatedAt;
  final bool urgent;

  Map<String, Object?> toJson() => _$HealthReadingOutToJson(this);
}
