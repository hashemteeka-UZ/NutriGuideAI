// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'carb_band_out.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CarbBandOut _$CarbBandOutFromJson(Map<String, dynamic> json) => CarbBandOut(
  carbMaxG: json['carb_max_g'] as num,
  carbMinG: json['carb_min_g'] as num,
  meanGlucoseMgdl: json['mean_glucose_mgdl'] as num,
  n: (json['n'] as num).toInt(),
);

Map<String, dynamic> _$CarbBandOutToJson(CarbBandOut instance) =>
    <String, dynamic>{
      'carb_max_g': instance.carbMaxG,
      'carb_min_g': instance.carbMinG,
      'mean_glucose_mgdl': instance.meanGlucoseMgdl,
      'n': instance.n,
    };
