// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'label_vision_out.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

LabelVisionOut _$LabelVisionOutFromJson(Map<String, dynamic> json) =>
    LabelVisionOut(
      model: json['model'] as String,
      per100: LabelPer100.fromJson(json['per100'] as Map<String, dynamic>),
      name: json['name'] as String?,
      isDrink: json['is_drink'] as bool? ?? false,
    );

Map<String, dynamic> _$LabelVisionOutToJson(LabelVisionOut instance) =>
    <String, dynamic>{
      'is_drink': instance.isDrink,
      'model': instance.model,
      'name': instance.name,
      'per100': instance.per100.toJson(),
    };
