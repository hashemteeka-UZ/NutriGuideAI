// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'product_label.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ProductLabel _$ProductLabelFromJson(Map<String, dynamic> json) => ProductLabel(
  per100: Per100In.fromJson(json['per100'] as Map<String, dynamic>),
  isDrink: json['is_drink'] as bool? ?? false,
  brand: json['brand'] as String?,
  name: json['name'] as String?,
  servingG: json['serving_g'] as num?,
);

Map<String, dynamic> _$ProductLabelToJson(ProductLabel instance) =>
    <String, dynamic>{
      'brand': instance.brand,
      'is_drink': instance.isDrink,
      'name': instance.name,
      'per100': instance.per100.toJson(),
      'serving_g': instance.servingG,
    };
