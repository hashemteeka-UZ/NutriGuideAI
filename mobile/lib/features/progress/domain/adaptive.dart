/// Adaptive calories (v2): the server's suggestion, without generated types.
enum AdaptiveStatus {
  insufficientData,
  unreliable,
  noChange,
  cooldown,
  atLimit,
  suggest,
}

class AdaptiveTrendPoint {
  const AdaptiveTrendPoint({
    required this.day,
    required this.trendKg,
    this.weightKg,
  });

  final DateTime day;
  final double trendKg;
  final double? weightKg;
}

class AdaptiveView {
  const AdaptiveView({
    required this.status,
    required this.windowDays,
    required this.loggedDays,
    required this.weights,
    required this.trend,
    required this.currentTdeeKcal,
    required this.currentTargetKcal,
    this.meanIntakeKcal,
    this.weightChangeKg,
    this.estimatedTdeeKcal,
    this.proposedTargetKcal,
    this.changeKcal,
    this.nextPossibleOn,
  });

  final AdaptiveStatus status;
  final int windowDays;
  final int loggedDays;
  final int weights;
  final List<AdaptiveTrendPoint> trend;
  final int currentTdeeKcal;
  final int currentTargetKcal;
  final int? meanIntakeKcal;
  final double? weightChangeKg;
  final int? estimatedTdeeKcal;
  final int? proposedTargetKcal;
  final int? changeKcal;
  final DateTime? nextPossibleOn;

  bool get canAccept =>
      status == AdaptiveStatus.suggest && proposedTargetKcal != null;
}

/// The data the server asks for before it estimates (adaptive_v1).
const adaptiveMinDays = 14;
const adaptiveMinWeights = 3;
const adaptiveMinLoggedPercent = 70;
