import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/ui/kit.dart';
import '../../plan/presentation/plan_format.dart';
import '../data/adaptive_api.dart';
import '../domain/adaptive.dart';

/// Adaptive calories on the weight tab: the trend line and, when the server
/// proposes one, a capped change the user accepts or skips. Nothing changes
/// without a tap.
class AdaptiveCard extends ConsumerStatefulWidget {
  const AdaptiveCard({super.key});

  @override
  ConsumerState<AdaptiveCard> createState() => _AdaptiveCardState();
}

class _AdaptiveCardState extends ConsumerState<AdaptiveCard> {
  var _busy = false;

  Future<void> _accept() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(adaptiveAcceptProvider)();
      messenger.showSnackBar(SnackBar(content: Text(l10n.adaptiveAccepted)));
    } on Object {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.adaptiveAcceptFailed)),
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(adaptiveSuggestionProvider).asData?.value;
    if (view == null || ref.watch(adaptiveDismissedProvider)) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final theme = Theme.of(context);
    return Container(
      key: const Key('adaptive-card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(cardRadius),
        border: Border.all(
          color: view.canAccept ? colors.brand : colors.line,
          width: view.canAccept ? 1.5 : 1,
        ),
        boxShadow: softShadow(colors),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.insights_rounded, color: colors.brand),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.adaptiveTitle,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (view.trend.length >= 2) ...<Widget>[
            const SizedBox(height: 12),
            SizedBox(
              key: const Key('adaptive-trend'),
              height: 96,
              child: CustomPaint(
                painter: TrendPainter(
                  points: view.trend,
                  line: colors.brand,
                  dot: colors.fg2,
                  rtl: Directionality.of(context) == TextDirection.rtl,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.adaptiveTrendLegend,
              style: theme.textTheme.labelSmall?.copyWith(color: colors.fg2),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            adaptiveMessage(context, l10n, view),
            key: const Key('adaptive-message'),
          ),
          if (view.canAccept) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              l10n.adaptiveProposal(
                formatWhole(context, view.currentTargetKcal),
                formatWhole(context, view.proposedTargetKcal!),
              ),
              key: const Key('adaptive-proposal'),
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.adaptiveNote,
              style: theme.textTheme.bodySmall?.copyWith(color: colors.fg2),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              children: <Widget>[
                TextButton(
                  key: const Key('adaptive-later'),
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: _busy
                      ? null
                      : () => ref
                            .read(adaptiveDismissedProvider.notifier)
                            .dismiss(),
                  child: Text(l10n.adaptiveLater),
                ),
                FilledButton(
                  key: const Key('adaptive-accept'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: _busy ? null : () => unawaited(_accept()),
                  child: Text(l10n.adaptiveAccept),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// One sentence per status; SUGGEST explains the reason with the numbers.
String adaptiveMessage(
  BuildContext context,
  AppLocalizations l10n,
  AdaptiveView view,
) {
  String whole(num value) => formatWhole(context, value);
  return switch (view.status) {
    // Generated arguments are in alphabetical order of the placeholders.
    AdaptiveStatus.insufficientData => l10n.adaptiveInsufficient(
      whole(view.loggedDays), // logged
      whole(adaptiveMinDays), // minDays
      whole(adaptiveMinWeights), // minWeights
      whole(adaptiveMinLoggedPercent), // percent
      whole(view.weights), // weights
    ),
    AdaptiveStatus.unreliable => l10n.adaptiveUnreliable,
    AdaptiveStatus.noChange => l10n.adaptiveNoChange(
      whole(view.currentTargetKcal),
    ),
    AdaptiveStatus.cooldown => l10n.adaptiveCooldown(
      view.nextPossibleOn == null
          ? '—'
          : formatMonthDay(context, view.nextPossibleOn!),
    ),
    AdaptiveStatus.atLimit => l10n.adaptiveAtLimit,
    AdaptiveStatus.suggest => l10n.adaptiveReason(
      _signedKg(context, l10n, view.weightChangeKg ?? 0), // change
      whole(view.currentTdeeKcal), // current
      whole(view.windowDays), // days
      whole(view.estimatedTdeeKcal ?? 0), // estimated
      whole(view.meanIntakeKcal ?? 0), // intake
    ),
  };
}

/// «−0.4 كغ» with left-to-right marks so the sign stays first in RTL.
String _signedKg(BuildContext context, AppLocalizations l10n, double change) {
  final lrm = String.fromCharCode(0x200E);
  final sign = change > 0 ? '+' : (change < 0 ? '−' : '');
  final value = formatFixed(context, change.abs(), 1);
  return l10n.weightKgValue('$lrm$sign$value$lrm');
}

/// The EMA trend as a line and the weigh-ins as dots. Time runs from the
/// start side to the end side, like the weight chart.
class TrendPainter extends CustomPainter {
  TrendPainter({
    required this.points,
    required this.line,
    required this.dot,
    required this.rtl,
  });

  final List<AdaptiveTrendPoint> points;
  final Color line;
  final Color dot;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    final values = <double>[
      for (final point in points) ...<double>[point.trendKg, ?point.weightKg],
    ];
    final low = values.reduce(math.min) - 0.3;
    final high = values.reduce(math.max) + 0.3;
    final start = points.first.day;
    final days = math.max(1, points.last.day.difference(start).inDays);
    double xOf(DateTime day) {
      final x = day.difference(start).inDays / days * size.width;
      return rtl ? size.width - x : x;
    }

    double yOf(double kg) =>
        size.height - (kg - low) / (high - low) * size.height;

    final path = Path();
    for (var index = 0; index < points.length; index++) {
      final offset = Offset(xOf(points[index].day), yOf(points[index].trendKg));
      if (index == 0) {
        path.moveTo(offset.dx, offset.dy);
      } else {
        path.lineTo(offset.dx, offset.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round,
    );
    final dotPaint = Paint()..color = dot;
    for (final point in points) {
      final kg = point.weightKg;
      if (kg != null) {
        canvas.drawCircle(Offset(xOf(point.day), yOf(kg)), 3, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(TrendPainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.line != line ||
        oldDelegate.rtl != rtl;
  }
}
