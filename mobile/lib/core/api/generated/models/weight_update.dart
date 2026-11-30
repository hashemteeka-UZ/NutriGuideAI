// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'weight_update_source.dart';

part 'weight_update.g.dart';

@JsonSerializable()
class WeightUpdate {
  const WeightUpdate({
    required this.updatedAt,
    required this.weightKg,
    this.source = WeightUpdateSource.manual,
    this.deviceName,
    this.externalId,
  });

  factory WeightUpdate.fromJson(Map<String, Object?> json) =>
      _$WeightUpdateFromJson(json);

  @JsonKey(name: 'device_name')
  final String? deviceName;
  @JsonKey(name: 'external_id')
  final String? externalId;
  final WeightUpdateSource source;
  @JsonKey(name: 'updated_at')
  final DateTime updatedAt;
  @JsonKey(name: 'weight_kg')
  final num weightKg;

  Map<String, Object?> toJson() => _$WeightUpdateToJson(this);
}
