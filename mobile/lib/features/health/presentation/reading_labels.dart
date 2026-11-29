import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/emergency.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/ui/kit.dart';
import '../domain/reading.dart';

String categoryLabel(AppLocalizations l10n, ReadingCategory category) {
  return switch (category) {
    ReadingCategory.bpNormal => l10n.catBpNormal,
    ReadingCategory.bpElevated => l10n.catBpElevated,
    ReadingCategory.bpStage1 => l10n.catBpStage1,
    ReadingCategory.bpStage2 => l10n.catBpStage2,
    ReadingCategory.bpCrisis => l10n.catBpCrisis,
    ReadingCategory.glucoseLow => l10n.catGlucoseLow,
    ReadingCategory.glucoseBelowTarget => l10n.catGlucoseBelow,
    ReadingCategory.glucoseInTarget => l10n.catGlucoseIn,
    ReadingCategory.glucoseAboveTarget => l10n.catGlucoseAbove,
    ReadingCategory.glucoseHigh => l10n.catGlucoseHigh,
  };
}

String contextLabel(AppLocalizations l10n, GlucoseContext context) {
  return switch (context) {
    GlucoseContext.fasting => l10n.ctxFasting,
    GlucoseContext.beforeMeal => l10n.ctxBeforeMeal,
    GlucoseContext.afterMeal2h => l10n.ctxAfterMeal,
    GlucoseContext.random => l10n.ctxRandom,
  };
}

Color toneColor(AppColors colors, ReadingTone tone) {
  return switch (tone) {
    ReadingTone.good => colors.ok,
    ReadingTone.watch => colors.part,
    ReadingTone.high => colors.warn,
    ReadingTone.danger => colors.danger,
  };
}

String readingUnit(AppLocalizations l10n, ReadingKind kind) {
  return kind == ReadingKind.bloodPressure
      ? l10n.readingUnitMmhg
      : l10n.readingUnitMgdl;
}

/// «السبت 21 نوفمبر · 08:15».
String formatReadingTime(BuildContext context, DateTime at) {
  final locale = Localizations.localeOf(context).toString();
  final day = (DateFormat(
    'EEEE d MMMM',
    locale,
  )..useNativeDigits = false).format(at);
  final time = (DateFormat.Hm(locale)..useNativeDigits = false).format(at);
  return '$day · $time';
}

/// The coloured category pill of one reading.
class CategoryPill extends StatelessWidget {
  const CategoryPill({required this.category, super.key});

  final ReadingCategory category;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return StateBadge(
      label: categoryLabel(AppLocalizations.of(context), category),
      color: toneColor(colors, category.tone),
    );
  }
}

/// The red safety banner of an urgent reading.
class UrgentBanner extends StatelessWidget {
  const UrgentBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const Key('urgent-banner'),
        padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: colors.danger.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.danger.withValues(alpha: 0.5)),
        ),
        child: Row(
          children: <Widget>[
            Icon(Icons.emergency_outlined, color: colors.danger),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                AppLocalizations.of(context)
                    .healthUrgentBanner(emergencyNumber),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: colors.danger,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
