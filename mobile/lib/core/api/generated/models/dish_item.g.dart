// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'dish_item.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

DishItem _$DishItemFromJson(Map<String, dynamic> json) => DishItem(
  grams: json['grams'] as num,
  label: json['label'] as String,
  ingredientId: (json['ingredient_id'] as num?)?.toInt(),
  productBarcode: json['product_barcode'] as String?,
);

Map<String, dynamic> _$DishItemToJson(DishItem instance) => <String, dynamic>{
  'grams': instance.grams,
  'ingredient_id': instance.ingredientId,
  'label': instance.label,
  'product_barcode': instance.productBarcode,
};
