// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'cook_with_match_out.dart';

part 'cook_with_out.g.dart';

@JsonSerializable()
class CookWithOut {
  const CookWithOut({
    required this.matches,
    this.remainingKcal,
  });
  
  factory CookWithOut.fromJson(Map<String, Object?> json) => _$CookWithOutFromJson(json);
  
  final List<CookWithMatchOut> matches;
  @JsonKey(name: 'remaining_kcal')
  final int? remainingKcal;

  Map<String, Object?> toJson() => _$CookWithOutToJson(this);
}
