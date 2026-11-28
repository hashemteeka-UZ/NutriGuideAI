// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'traffic_lights.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

TrafficLights _$TrafficLightsFromJson(Map<String, dynamic> json) =>
    TrafficLights(
      fat: TrafficLightsFat.fromJson(json['fat'] as String),
      salt: TrafficLightsSalt.fromJson(json['salt'] as String),
      saturates: TrafficLightsSaturates.fromJson(json['saturates'] as String),
      sugars: TrafficLightsSugars.fromJson(json['sugars'] as String),
    );

Map<String, dynamic> _$TrafficLightsToJson(TrafficLights instance) =>
    <String, dynamic>{
      'fat': instance.fat.toJson(),
      'salt': instance.salt.toJson(),
      'saturates': instance.saturates.toJson(),
      'sugars': instance.sugars.toJson(),
    };
