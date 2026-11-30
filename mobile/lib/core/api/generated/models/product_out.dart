// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'per100.dart';
import 'product_evaluation.dart';
import 'product_out_nutriscore.dart';
import 'product_out_source.dart';

part 'product_out.g.dart';

@JsonSerializable()
class ProductOut {
  const ProductOut({
    required this.allergens,
    required this.barcode,
    required this.evaluation,
    required this.fetchedAt,
    required this.per100,
    required this.source,
    this.isDrink = false,
    this.brand,
    this.imageUrl,
    this.name,
    this.nameAr,
    this.nutriscore,
    this.servingG,
  });

  factory ProductOut.fromJson(Map<String, Object?> json) =>
      _$ProductOutFromJson(json);

  final List<String> allergens;
  final String barcode;
  final String? brand;
  final ProductEvaluation evaluation;
  @JsonKey(name: 'fetched_at')
  final DateTime fetchedAt;
  @JsonKey(name: 'image_url')
  final String? imageUrl;
  @JsonKey(name: 'is_drink')
  final bool isDrink;
  final String? name;
  @JsonKey(name: 'name_ar')
  final String? nameAr;
  final ProductOutNutriscore? nutriscore;
  final Per100 per100;
  @JsonKey(name: 'serving_g')
  final num? servingG;
  final ProductOutSource source;

  Map<String, Object?> toJson() => _$ProductOutToJson(this);
}
