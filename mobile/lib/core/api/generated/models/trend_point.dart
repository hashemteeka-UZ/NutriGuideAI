// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'trend_point.g.dart';

@JsonSerializable()
class TrendPoint {
  const TrendPoint({
    required this.day,
    required this.trendKg,
    this.weightKg,
  });
  
  factory TrendPoint.fromJson(Map<String, Object?> json) => _$TrendPointFromJson(json);
  
  final DateTime day;
  @JsonKey(name: 'trend_kg')
  final num trendKg;
  @JsonKey(name: 'weight_kg')
  final num? weightKg;

  Map<String, Object?> toJson() => _$TrendPointToJson(this);
}
