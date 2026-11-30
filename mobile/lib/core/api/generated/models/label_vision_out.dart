// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'label_per100.dart';

part 'label_vision_out.g.dart';

/// A label reading for the user to confirm. Saving is a separate call.
@JsonSerializable()
class LabelVisionOut {
  const LabelVisionOut({
    required this.model,
    required this.per100,
    this.name,
    this.isDrink = false,
  });

  factory LabelVisionOut.fromJson(Map<String, Object?> json) =>
      _$LabelVisionOutFromJson(json);

  @JsonKey(name: 'is_drink')
  final bool isDrink;
  final String model;
  final String? name;
  final LabelPer100 per100;

  Map<String, Object?> toJson() => _$LabelVisionOutToJson(this);
}
