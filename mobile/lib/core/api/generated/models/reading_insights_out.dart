// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'carb_band_out.dart';
import 'sodium_blood_pressure_out.dart';

part 'reading_insights_out.g.dart';

@JsonSerializable()
class ReadingInsightsOut {
  const ReadingInsightsOut({
    required this.dateFrom,
    required this.dateTo,
    required this.days,
    this.bloodPressure,
    this.glucose,
  });

  factory ReadingInsightsOut.fromJson(Map<String, Object?> json) =>
      _$ReadingInsightsOutFromJson(json);

  @JsonKey(name: 'blood_pressure')
  final SodiumBloodPressureOut? bloodPressure;
  @JsonKey(name: 'date_from')
  final DateTime dateFrom;
  @JsonKey(name: 'date_to')
  final DateTime dateTo;
  final int days;
  final List<CarbBandOut>? glucose;

  Map<String, Object?> toJson() => _$ReadingInsightsOutToJson(this);
}
