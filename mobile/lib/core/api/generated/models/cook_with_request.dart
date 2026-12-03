// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'cook_with_request.g.dart';

@JsonSerializable()
class CookWithRequest {
  const CookWithRequest({
    required this.ingredientIds,
  });
  
  factory CookWithRequest.fromJson(Map<String, Object?> json) => _$CookWithRequestFromJson(json);
  
  @JsonKey(name: 'ingredient_ids')
  final List<int> ingredientIds;

  Map<String, Object?> toJson() => _$CookWithRequestToJson(this);
}
