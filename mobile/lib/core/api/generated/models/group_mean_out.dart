// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'group_mean_out.g.dart';

@JsonSerializable()
class GroupMeanOut {
  const GroupMeanOut({
    required this.mean,
    required this.n,
  });
  
  factory GroupMeanOut.fromJson(Map<String, Object?> json) => _$GroupMeanOutFromJson(json);
  
  final num mean;
  final int n;

  Map<String, Object?> toJson() => _$GroupMeanOutToJson(this);
}
