// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'reading_insights_out.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ReadingInsightsOut _$ReadingInsightsOutFromJson(Map<String, dynamic> json) =>
    ReadingInsightsOut(
      dateFrom: DateTime.parse(json['date_from'] as String),
      dateTo: DateTime.parse(json['date_to'] as String),
      days: (json['days'] as num).toInt(),
      bloodPressure: json['blood_pressure'] == null
          ? null
          : SodiumBloodPressureOut.fromJson(
              json['blood_pressure'] as Map<String, dynamic>,
            ),
      glucose: (json['glucose'] as List<dynamic>?)
          ?.map((e) => CarbBandOut.fromJson(e as Map<String, dynamic>))
          .toList(),
    );

Map<String, dynamic> _$ReadingInsightsOutToJson(ReadingInsightsOut instance) =>
    <String, dynamic>{
      'blood_pressure': instance.bloodPressure?.toJson(),
      'date_from': instance.dateFrom.toIso8601String(),
      'date_to': instance.dateTo.toIso8601String(),
      'days': instance.days,
      'glucose': instance.glucose?.map((e) => e.toJson()).toList(),
    };
