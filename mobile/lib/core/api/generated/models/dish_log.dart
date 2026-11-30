// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'dish_item.dart';
import 'meal_slot.dart';

part 'dish_log.g.dart';

@JsonSerializable()
class DishLog {
  const DishLog({
    required this.clientUuid,
    required this.consumedAt,
    required this.items,
    required this.kind,
    required this.label,
    this.slot,
  });

  factory DishLog.fromJson(Map<String, Object?> json) =>
      _$DishLogFromJson(json);

  @JsonKey(name: 'client_uuid')
  final String clientUuid;
  @JsonKey(name: 'consumed_at')
  final DateTime consumedAt;
  final List<DishItem> items;
  final String kind;
  final String label;
  final MealSlot? slot;

  Map<String, Object?> toJson() => _$DishLogToJson(this);
}
