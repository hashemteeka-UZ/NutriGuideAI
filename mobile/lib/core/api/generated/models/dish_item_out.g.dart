// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'dish_item_out.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

DishItemOut _$DishItemOutFromJson(Map<String, dynamic> json) => DishItemOut(
  grams: json['grams'] as num,
  label: json['label'] as String,
  ingredientId: (json['ingredient_id'] as num?)?.toInt(),
  productBarcode: json['product_barcode'] as String?,
);

Map<String, dynamic> _$DishItemOutToJson(DishItemOut instance) =>
    <String, dynamic>{
      'grams': instance.grams,
      'ingredient_id': instance.ingredientId,
      'label': instance.label,
      'product_barcode': instance.productBarcode,
    };
