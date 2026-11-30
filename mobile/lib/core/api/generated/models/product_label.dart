// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'per100_in.dart';

part 'product_label.g.dart';

/// Values the user confirmed from the package label (read on the phone).
@JsonSerializable()
class ProductLabel {
  const ProductLabel({
    required this.per100,
    this.isDrink = false,
    this.brand,
    this.name,
    this.servingG,
  });

  factory ProductLabel.fromJson(Map<String, Object?> json) =>
      _$ProductLabelFromJson(json);

  final String? brand;
  @JsonKey(name: 'is_drink')
  final bool isDrink;
  final String? name;
  final Per100In per100;
  @JsonKey(name: 'serving_g')
  final num? servingG;

  Map<String, Object?> toJson() => _$ProductLabelToJson(this);
}
