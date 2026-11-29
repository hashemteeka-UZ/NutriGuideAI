// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'nutrition_preview.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

NutritionPreview _$NutritionPreviewFromJson(Map<String, dynamic> json) =>
    NutritionPreview(
      complete: json['complete'] as bool? ?? false,
      carbsG: json['carbs_g'] as num?,
      energyKcal: json['energy_kcal'] as num?,
      fatG: json['fat_g'] as num?,
      proteinG: json['protein_g'] as num?,
      sodiumMg: json['sodium_mg'] as num?,
    );

Map<String, dynamic> _$NutritionPreviewToJson(NutritionPreview instance) =>
    <String, dynamic>{
      'carbs_g': instance.carbsG,
      'complete': instance.complete,
      'energy_kcal': instance.energyKcal,
      'fat_g': instance.fatG,
      'protein_g': instance.proteinG,
      'sodium_mg': instance.sodiumMg,
    };
