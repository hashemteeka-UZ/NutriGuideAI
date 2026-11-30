// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'dish_item.g.dart';

/// One part of a dish: a catalog ingredient or a product looked up by barcode first.
@JsonSerializable()
class DishItem {
  const DishItem({
    required this.grams,
    required this.label,
    this.ingredientId,
    this.productBarcode,
  });

  factory DishItem.fromJson(Map<String, Object?> json) =>
      _$DishItemFromJson(json);

  final num grams;
  @JsonKey(name: 'ingredient_id')
  final int? ingredientId;
  final String label;
  @JsonKey(name: 'product_barcode')
  final String? productBarcode;

  Map<String, Object?> toJson() => _$DishItemToJson(this);
}
