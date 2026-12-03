// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'cook_with_out.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CookWithOut _$CookWithOutFromJson(Map<String, dynamic> json) => CookWithOut(
  matches: (json['matches'] as List<dynamic>)
      .map((e) => CookWithMatchOut.fromJson(e as Map<String, dynamic>))
      .toList(),
  remainingKcal: (json['remaining_kcal'] as num?)?.toInt(),
);

Map<String, dynamic> _$CookWithOutToJson(CookWithOut instance) =>
    <String, dynamic>{
      'matches': instance.matches.map((e) => e.toJson()).toList(),
      'remaining_kcal': instance.remainingKcal,
    };
