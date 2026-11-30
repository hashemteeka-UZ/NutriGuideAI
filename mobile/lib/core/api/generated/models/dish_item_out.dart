// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'dish_item_out.g.dart';

@JsonSerializable()
class DishItemOut {
  const DishItemOut({
    required this.grams,
    required this.label,
    this.ingredientId,
    this.productBarcode,
  });

  factory DishItemOut.fromJson(Map<String, Object?> json) =>
      _$DishItemOutFromJson(json);

  final num grams;
  @JsonKey(name: 'ingredient_id')
  final int? ingredientId;
  final String label;
  @JsonKey(name: 'product_barcode')
  final String? productBarcode;

  Map<String, Object?> toJson() => _$DishItemOutToJson(this);
}
