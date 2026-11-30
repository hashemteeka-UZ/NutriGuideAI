// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'label_per100.g.dart';

/// Per 100 g as read from a label. Null means the label did not print it.
@JsonSerializable()
class LabelPer100 {
  const LabelPer100({
    this.carbsG,
    this.cholesterolMg,
    this.energyKcal,
    this.fatG,
    this.fiberG,
    this.potassiumMg,
    this.proteinG,
    this.saltG,
    this.satFatG,
    this.sodiumMg,
    this.sugarsG,
  });

  factory LabelPer100.fromJson(Map<String, Object?> json) =>
      _$LabelPer100FromJson(json);

  @JsonKey(name: 'carbs_g')
  final num? carbsG;
  @JsonKey(name: 'cholesterol_mg')
  final num? cholesterolMg;
  @JsonKey(name: 'energy_kcal')
  final num? energyKcal;
  @JsonKey(name: 'fat_g')
  final num? fatG;
  @JsonKey(name: 'fiber_g')
  final num? fiberG;
  @JsonKey(name: 'potassium_mg')
  final num? potassiumMg;
  @JsonKey(name: 'protein_g')
  final num? proteinG;
  @JsonKey(name: 'salt_g')
  final num? saltG;
  @JsonKey(name: 'sat_fat_g')
  final num? satFatG;
  @JsonKey(name: 'sodium_mg')
  final num? sodiumMg;
  @JsonKey(name: 'sugars_g')
  final num? sugarsG;

  Map<String, Object?> toJson() => _$LabelPer100ToJson(this);
}
