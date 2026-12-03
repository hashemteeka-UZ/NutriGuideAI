// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'catalog_candidate.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CatalogCandidate _$CatalogCandidateFromJson(Map<String, dynamic> json) =>
    CatalogCandidate(
      mealId: (json['meal_id'] as num).toInt(),
      name: json['name'] as String,
      nutrition: NutritionPreview.fromJson(
        json['nutrition'] as Map<String, dynamic>,
      ),
      safety: SafetyVerdict.fromJson(json['safety'] as Map<String, dynamic>),
      score: json['score'] as num,
    );

Map<String, dynamic> _$CatalogCandidateToJson(CatalogCandidate instance) =>
    <String, dynamic>{
      'meal_id': instance.mealId,
      'name': instance.name,
      'nutrition': instance.nutrition.toJson(),
      'safety': instance.safety.toJson(),
      'score': instance.score,
    };
