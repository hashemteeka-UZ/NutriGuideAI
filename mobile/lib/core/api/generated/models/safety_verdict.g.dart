// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'safety_verdict.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SafetyVerdict _$SafetyVerdictFromJson(Map<String, dynamic> json) =>
    SafetyVerdict(
      codes: (json['codes'] as List<dynamic>).map((e) => e as String).toList(),
      eligible: json['eligible'] as bool,
    );

Map<String, dynamic> _$SafetyVerdictToJson(SafetyVerdict instance) =>
    <String, dynamic>{'codes': instance.codes, 'eligible': instance.eligible};
