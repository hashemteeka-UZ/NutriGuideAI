// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'carb_band_out.g.dart';

@JsonSerializable()
class CarbBandOut {
  const CarbBandOut({
    required this.carbMaxG,
    required this.carbMinG,
    required this.meanGlucoseMgdl,
    required this.n,
  });

  factory CarbBandOut.fromJson(Map<String, Object?> json) =>
      _$CarbBandOutFromJson(json);

  @JsonKey(name: 'carb_max_g')
  final num carbMaxG;
  @JsonKey(name: 'carb_min_g')
  final num carbMinG;
  @JsonKey(name: 'mean_glucose_mgdl')
  final num meanGlucoseMgdl;
  final int n;

  Map<String, Object?> toJson() => _$CarbBandOutToJson(this);
}
