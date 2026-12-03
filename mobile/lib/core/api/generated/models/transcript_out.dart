// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'transcript_out.g.dart';

@JsonSerializable()
class TranscriptOut {
  const TranscriptOut({
    required this.text,
  });
  
  factory TranscriptOut.fromJson(Map<String, Object?> json) => _$TranscriptOutFromJson(json);
  
  final String text;

  Map<String, Object?> toJson() => _$TranscriptOutToJson(this);
}
