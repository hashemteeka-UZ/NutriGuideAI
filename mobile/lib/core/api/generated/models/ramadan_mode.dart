// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'ramadan_mode.g.dart';

/// Ramadan meal timing: suhoor and iftar instead of three meals (v2).
@JsonSerializable()
class RamadanMode {
  const RamadanMode({
    required this.enabled,
  });
  
  factory RamadanMode.fromJson(Map<String, Object?> json) => _$RamadanModeFromJson(json);
  
  final bool enabled;

  Map<String, Object?> toJson() => _$RamadanModeToJson(this);
}
