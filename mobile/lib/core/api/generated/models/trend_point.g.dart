// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'trend_point.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

TrendPoint _$TrendPointFromJson(Map<String, dynamic> json) => TrendPoint(
  day: DateTime.parse(json['day'] as String),
  trendKg: json['trend_kg'] as num,
  weightKg: json['weight_kg'] as num?,
);

Map<String, dynamic> _$TrendPointToJson(TrendPoint instance) =>
    <String, dynamic>{
      'day': instance.day.toIso8601String(),
      'trend_kg': instance.trendKg,
      'weight_kg': instance.weightKg,
    };
