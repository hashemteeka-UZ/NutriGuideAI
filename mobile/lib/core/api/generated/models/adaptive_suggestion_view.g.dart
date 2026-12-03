// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'adaptive_suggestion_view.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AdaptiveSuggestionView _$AdaptiveSuggestionViewFromJson(
  Map<String, dynamic> json,
) => AdaptiveSuggestionView(
  currentTargetKcal: (json['current_target_kcal'] as num).toInt(),
  currentTdeeKcal: (json['current_tdee_kcal'] as num).toInt(),
  dateFrom: DateTime.parse(json['date_from'] as String),
  dateTo: DateTime.parse(json['date_to'] as String),
  loggedDays: (json['logged_days'] as num).toInt(),
  status: AdaptiveSuggestionViewStatus.fromJson(json['status'] as String),
  trend: (json['trend'] as List<dynamic>)
      .map((e) => TrendPoint.fromJson(e as Map<String, dynamic>))
      .toList(),
  weights: (json['weights'] as num).toInt(),
  windowDays: (json['window_days'] as num).toInt(),
  changeKcal: (json['change_kcal'] as num?)?.toInt(),
  estimatedTdeeKcal: (json['estimated_tdee_kcal'] as num?)?.toInt(),
  meanIntakeKcal: (json['mean_intake_kcal'] as num?)?.toInt(),
  nextPossibleOn: json['next_possible_on'] == null
      ? null
      : DateTime.parse(json['next_possible_on'] as String),
  proposedTargetKcal: (json['proposed_target_kcal'] as num?)?.toInt(),
  weightChangeKg: json['weight_change_kg'] as num?,
);

Map<String, dynamic> _$AdaptiveSuggestionViewToJson(
  AdaptiveSuggestionView instance,
) => <String, dynamic>{
  'change_kcal': instance.changeKcal,
  'current_target_kcal': instance.currentTargetKcal,
  'current_tdee_kcal': instance.currentTdeeKcal,
  'date_from': instance.dateFrom.toIso8601String(),
  'date_to': instance.dateTo.toIso8601String(),
  'estimated_tdee_kcal': instance.estimatedTdeeKcal,
  'logged_days': instance.loggedDays,
  'mean_intake_kcal': instance.meanIntakeKcal,
  'next_possible_on': instance.nextPossibleOn?.toIso8601String(),
  'proposed_target_kcal': instance.proposedTargetKcal,
  'status': instance.status.toJson(),
  'trend': instance.trend.map((e) => e.toJson()).toList(),
  'weight_change_kg': instance.weightChangeKg,
  'weights': instance.weights,
  'window_days': instance.windowDays,
};
