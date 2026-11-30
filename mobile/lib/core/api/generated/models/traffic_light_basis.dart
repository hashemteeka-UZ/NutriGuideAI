// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'traffic_light_basis_fat.dart';
import 'traffic_light_basis_salt.dart';
import 'traffic_light_basis_saturates.dart';
import 'traffic_light_basis_sugars.dart';

part 'traffic_light_basis.g.dart';

/// PER_PORTION: the light is HIGH because of the amount in one large serving.
@JsonSerializable()
class TrafficLightBasis {
  const TrafficLightBasis({
    required this.fat,
    required this.salt,
    required this.saturates,
    required this.sugars,
  });

  factory TrafficLightBasis.fromJson(Map<String, Object?> json) =>
      _$TrafficLightBasisFromJson(json);

  final TrafficLightBasisFat fat;
  final TrafficLightBasisSalt salt;
  final TrafficLightBasisSaturates saturates;
  final TrafficLightBasisSugars sugars;

  Map<String, Object?> toJson() => _$TrafficLightBasisToJson(this);
}
