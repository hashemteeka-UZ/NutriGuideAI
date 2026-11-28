// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'traffic_light_basis.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

TrafficLightBasis _$TrafficLightBasisFromJson(Map<String, dynamic> json) =>
    TrafficLightBasis(
      fat: TrafficLightBasisFat.fromJson(json['fat'] as String),
      salt: TrafficLightBasisSalt.fromJson(json['salt'] as String),
      saturates: TrafficLightBasisSaturates.fromJson(
        json['saturates'] as String,
      ),
      sugars: TrafficLightBasisSugars.fromJson(json['sugars'] as String),
    );

Map<String, dynamic> _$TrafficLightBasisToJson(TrafficLightBasis instance) =>
    <String, dynamic>{
      'fat': instance.fat.toJson(),
      'salt': instance.salt.toJson(),
      'saturates': instance.saturates.toJson(),
      'sugars': instance.sugars.toJson(),
    };
