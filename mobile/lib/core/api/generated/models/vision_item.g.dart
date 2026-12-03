// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'vision_item.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

VisionItem _$VisionItemFromJson(Map<String, dynamic> json) => VisionItem(
  confidence: VisionItemConfidence.fromJson(json['confidence'] as String),
  grams: json['grams'] as num,
  nameAr: json['name_ar'] as String,
  nameEn: json['name_en'] as String,
  alternatives: (json['alternatives'] as List<dynamic>?)
      ?.map((e) => IngredientAlternative.fromJson(e as Map<String, dynamic>))
      .toList(),
  ingredientId: (json['ingredient_id'] as num?)?.toInt(),
  ingredientLabel: json['ingredient_label'] as String?,
);

Map<String, dynamic> _$VisionItemToJson(VisionItem instance) =>
    <String, dynamic>{
      'alternatives': instance.alternatives?.map((e) => e.toJson()).toList(),
      'confidence': instance.confidence.toJson(),
      'grams': instance.grams,
      'ingredient_id': instance.ingredientId,
      'ingredient_label': instance.ingredientLabel,
      'name_ar': instance.nameAr,
      'name_en': instance.nameEn,
    };
