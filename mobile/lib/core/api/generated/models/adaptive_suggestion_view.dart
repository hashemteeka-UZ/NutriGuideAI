// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'adaptive_suggestion_view_status.dart';
import 'trend_point.dart';

part 'adaptive_suggestion_view.g.dart';

/// SUGGEST carries proposed_target_kcal; every other status leaves the target as it is.
@JsonSerializable()
class AdaptiveSuggestionView {
  const AdaptiveSuggestionView({
    required this.currentTargetKcal,
    required this.currentTdeeKcal,
    required this.dateFrom,
    required this.dateTo,
    required this.loggedDays,
    required this.status,
    required this.trend,
    required this.weights,
    required this.windowDays,
    this.changeKcal,
    this.estimatedTdeeKcal,
    this.meanIntakeKcal,
    this.nextPossibleOn,
    this.proposedTargetKcal,
    this.weightChangeKg,
  });

  factory AdaptiveSuggestionView.fromJson(Map<String, Object?> json) =>
      _$AdaptiveSuggestionViewFromJson(json);

  @JsonKey(name: 'change_kcal')
  final int? changeKcal;
  @JsonKey(name: 'current_target_kcal')
  final int currentTargetKcal;
  @JsonKey(name: 'current_tdee_kcal')
  final int currentTdeeKcal;
  @JsonKey(name: 'date_from')
  final DateTime dateFrom;
  @JsonKey(name: 'date_to')
  final DateTime dateTo;
  @JsonKey(name: 'estimated_tdee_kcal')
  final int? estimatedTdeeKcal;
  @JsonKey(name: 'logged_days')
  final int loggedDays;
  @JsonKey(name: 'mean_intake_kcal')
  final int? meanIntakeKcal;
  @JsonKey(name: 'next_possible_on')
  final DateTime? nextPossibleOn;
  @JsonKey(name: 'proposed_target_kcal')
  final int? proposedTargetKcal;
  final AdaptiveSuggestionViewStatus status;
  final List<TrendPoint> trend;
  @JsonKey(name: 'weight_change_kg')
  final num? weightChangeKg;
  final int weights;
  @JsonKey(name: 'window_days')
  final int windowDays;

  Map<String, Object?> toJson() => _$AdaptiveSuggestionViewToJson(this);
}
