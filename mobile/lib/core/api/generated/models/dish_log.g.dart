// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'dish_log.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

DishLog _$DishLogFromJson(Map<String, dynamic> json) => DishLog(
  clientUuid: json['client_uuid'] as String,
  consumedAt: DateTime.parse(json['consumed_at'] as String),
  items: (json['items'] as List<dynamic>)
      .map((e) => DishItem.fromJson(e as Map<String, dynamic>))
      .toList(),
  kind: json['kind'] as String,
  label: json['label'] as String,
  slot: json['slot'] == null ? null : MealSlot.fromJson(json['slot'] as String),
);

Map<String, dynamic> _$DishLogToJson(DishLog instance) => <String, dynamic>{
  'client_uuid': instance.clientUuid,
  'consumed_at': instance.consumedAt.toIso8601String(),
  'items': instance.items.map((e) => e.toJson()).toList(),
  'kind': instance.kind,
  'label': instance.label,
  'slot': instance.slot?.toJson(),
};
