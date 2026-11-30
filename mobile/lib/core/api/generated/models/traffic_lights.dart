// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'traffic_lights_fat.dart';
import 'traffic_lights_salt.dart';
import 'traffic_lights_saturates.dart';
import 'traffic_lights_sugars.dart';

part 'traffic_lights.g.dart';

@JsonSerializable()
class TrafficLights {
  const TrafficLights({
    required this.fat,
    required this.salt,
    required this.saturates,
    required this.sugars,
  });

  factory TrafficLights.fromJson(Map<String, Object?> json) =>
      _$TrafficLightsFromJson(json);

  final TrafficLightsFat fat;
  final TrafficLightsSalt salt;
  final TrafficLightsSaturates saturates;
  final TrafficLightsSugars sugars;

  Map<String, Object?> toJson() => _$TrafficLightsToJson(this);
}
