// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sodium_blood_pressure_out.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SodiumBloodPressureOut _$SodiumBloodPressureOutFromJson(
  Map<String, dynamic> json,
) => SodiumBloodPressureOut(
  overLimit: GroupMeanOut.fromJson(json['over_limit'] as Map<String, dynamic>),
  sodiumLimitMg: json['sodium_limit_mg'] as num,
  withinLimit: GroupMeanOut.fromJson(
    json['within_limit'] as Map<String, dynamic>,
  ),
);

Map<String, dynamic> _$SodiumBloodPressureOutToJson(
  SodiumBloodPressureOut instance,
) => <String, dynamic>{
  'over_limit': instance.overLimit.toJson(),
  'sodium_limit_mg': instance.sodiumLimitMg,
  'within_limit': instance.withinLimit.toJson(),
};
