import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/generated/models/adaptive_suggestion_view.dart';
import '../../../core/api/generated/models/adaptive_suggestion_view_status.dart';
import '../../../core/network/dio_provider.dart';
import '../../plan/data/plan_providers.dart';
import '../domain/adaptive.dart';

/// `GET /me/targets/adaptive-suggestion` and its accept. Nothing changes until
/// the user taps accept; the server recomputes the suggestion itself.
class AdaptiveApi {
  AdaptiveApi(this._dio);

  final Dio _dio;

  Future<AdaptiveView> suggestion() async {
    final response = await _dio.get<Object>(
      '/api/v1/me/targets/adaptive-suggestion',
    );
    final data = response.data;
    if (data is! Map) {
      throw const FormatException('adaptive suggestion');
    }
    return adaptiveView(
      AdaptiveSuggestionView.fromJson(data.cast<String, Object?>()),
    );
  }

  Future<void> accept() async {
    await _dio.post<Object>('/api/v1/me/targets/adaptive-suggestion/accept');
  }
}

AdaptiveView adaptiveView(AdaptiveSuggestionView view) {
  return AdaptiveView(
    status: switch (view.status) {
      AdaptiveSuggestionViewStatus.suggest => AdaptiveStatus.suggest,
      AdaptiveSuggestionViewStatus.noChange => AdaptiveStatus.noChange,
      AdaptiveSuggestionViewStatus.cooldown => AdaptiveStatus.cooldown,
      AdaptiveSuggestionViewStatus.atLimit => AdaptiveStatus.atLimit,
      AdaptiveSuggestionViewStatus.unreliable => AdaptiveStatus.unreliable,
      AdaptiveSuggestionViewStatus.insufficientData ||
      AdaptiveSuggestionViewStatus.$unknown => AdaptiveStatus.insufficientData,
    },
    windowDays: view.windowDays,
    loggedDays: view.loggedDays,
    weights: view.weights,
    trend: <AdaptiveTrendPoint>[
      for (final point in view.trend)
        AdaptiveTrendPoint(
          day: point.day,
          trendKg: point.trendKg.toDouble(),
          weightKg: point.weightKg?.toDouble(),
        ),
    ],
    currentTdeeKcal: view.currentTdeeKcal,
    currentTargetKcal: view.currentTargetKcal,
    meanIntakeKcal: view.meanIntakeKcal,
    weightChangeKg: view.weightChangeKg?.toDouble(),
    estimatedTdeeKcal: view.estimatedTdeeKcal,
    proposedTargetKcal: view.proposedTargetKcal,
    changeKcal: view.changeKcal,
    nextPossibleOn: view.nextPossibleOn,
  );
}

final adaptiveApiProvider = Provider<AdaptiveApi>((ref) {
  return AdaptiveApi(ref.watch(dioProvider));
});

/// Null when the server cannot be reached: the card stays hidden offline.
final adaptiveSuggestionProvider = FutureProvider.autoDispose<AdaptiveView?>((
  ref,
) async {
  try {
    return await ref.watch(adaptiveApiProvider).suggestion();
  } on Object {
    return null;
  }
});

/// «ليس الآن» hides the card until the app restarts.
class AdaptiveDismissed extends Notifier<bool> {
  @override
  bool build() => false;

  void dismiss() => state = true;
}

final adaptiveDismissedProvider = NotifierProvider<AdaptiveDismissed, bool>(
  AdaptiveDismissed.new,
);

/// Accepts the suggestion, then reloads the target the planner uses.
final adaptiveAcceptProvider = Provider<Future<void> Function()>((ref) {
  return () async {
    await ref.read(adaptiveApiProvider).accept();
    await ref.read(userContextRefreshProvider)();
    ref.invalidate(adaptiveSuggestionProvider);
  };
});
