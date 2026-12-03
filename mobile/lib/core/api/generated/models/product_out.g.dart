// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'product_out.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ProductOut _$ProductOutFromJson(Map<String, dynamic> json) => ProductOut(
  allergens: (json['allergens'] as List<dynamic>)
      .map((e) => e as String)
      .toList(),
  barcode: json['barcode'] as String,
  evaluation: ProductEvaluation.fromJson(
    json['evaluation'] as Map<String, dynamic>,
  ),
  fetchedAt: DateTime.parse(json['fetched_at'] as String),
  per100: Per100.fromJson(json['per100'] as Map<String, dynamic>),
  source: ProductOutSource.fromJson(json['source'] as String),
  isDrink: json['is_drink'] as bool? ?? false,
  brand: json['brand'] as String?,
  imageUrl: json['image_url'] as String?,
  name: json['name'] as String?,
  nameAr: json['name_ar'] as String?,
  nutriscore: json['nutriscore'] == null
      ? null
      : ProductOutNutriscore.fromJson(json['nutriscore'] as String),
  servingG: json['serving_g'] as num?,
);

Map<String, dynamic> _$ProductOutToJson(ProductOut instance) =>
    <String, dynamic>{
      'allergens': instance.allergens,
      'barcode': instance.barcode,
      'brand': instance.brand,
      'evaluation': instance.evaluation.toJson(),
      'fetched_at': instance.fetchedAt.toIso8601String(),
      'image_url': instance.imageUrl,
      'is_drink': instance.isDrink,
      'name': instance.name,
      'name_ar': instance.nameAr,
      'nutriscore': instance.nutriscore?.toJson(),
      'per100': instance.per100.toJson(),
      'serving_g': instance.servingG,
      'source': instance.source.toJson(),
    };
