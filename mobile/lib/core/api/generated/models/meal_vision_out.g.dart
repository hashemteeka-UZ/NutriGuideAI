// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'meal_vision_out.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

MealVisionOut _$MealVisionOutFromJson(Map<String, dynamic> json) =>
    MealVisionOut(
      candidates: (json['candidates'] as List<dynamic>)
          .map((e) => CatalogCandidate.fromJson(e as Map<String, dynamic>))
          .toList(),
      confidence: MealVisionOutConfidence.fromJson(
        json['confidence'] as String,
      ),
      dishNameAr: json['dish_name_ar'] as String,
      dishNameEn: json['dish_name_en'] as String,
      isFood: json['is_food'] as bool,
      items: (json['items'] as List<dynamic>)
          .map((e) => VisionItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      model: json['model'] as String,
      nutrition: NutritionPreview.fromJson(
        json['nutrition'] as Map<String, dynamic>,
      ),
      safety: SafetyVerdict.fromJson(json['safety'] as Map<String, dynamic>),
      slot: MealVisionOutSlot.fromJson(json['slot'] as String),
    );

Map<String, dynamic> _$MealVisionOutToJson(MealVisionOut instance) =>
    <String, dynamic>{
      'candidates': instance.candidates.map((e) => e.toJson()).toList(),
      'confidence': instance.confidence.toJson(),
      'dish_name_ar': instance.dishNameAr,
      'dish_name_en': instance.dishNameEn,
      'is_food': instance.isFood,
      'items': instance.items.map((e) => e.toJson()).toList(),
      'model': instance.model,
      'nutrition': instance.nutrition.toJson(),
      'safety': instance.safety.toJson(),
      'slot': instance.slot.toJson(),
    };
