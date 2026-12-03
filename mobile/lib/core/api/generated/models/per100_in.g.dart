// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'per100_in.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Per100In _$Per100InFromJson(Map<String, dynamic> json) => Per100In(
  energyKcal: json['energy_kcal'] as num,
  carbsG: json['carbs_g'] as num?,
  cholesterolMg: json['cholesterol_mg'] as num?,
  fatG: json['fat_g'] as num?,
  fiberG: json['fiber_g'] as num?,
  potassiumMg: json['potassium_mg'] as num?,
  proteinG: json['protein_g'] as num?,
  saltG: json['salt_g'] as num?,
  satFatG: json['sat_fat_g'] as num?,
  sodiumMg: json['sodium_mg'] as num?,
  sugarsG: json['sugars_g'] as num?,
);

Map<String, dynamic> _$Per100InToJson(Per100In instance) => <String, dynamic>{
  'carbs_g': instance.carbsG,
  'cholesterol_mg': instance.cholesterolMg,
  'energy_kcal': instance.energyKcal,
  'fat_g': instance.fatG,
  'fiber_g': instance.fiberG,
  'potassium_mg': instance.potassiumMg,
  'protein_g': instance.proteinG,
  'salt_g': instance.saltG,
  'sat_fat_g': instance.satFatG,
  'sodium_mg': instance.sodiumMg,
  'sugars_g': instance.sugarsG,
};
