import 'dart:math' as math;
import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/l10n/app_localizations.dart';
import '../../health/domain/reading.dart';
import '../../health/presentation/reading_labels.dart';
import '../domain/report.dart';

/// Builds the dietitian PDF on the phone. [regular] and [bold] are the app's
/// own Arabic font files, embedded so the PDF reads the same everywhere.
Future<Uint8List> buildReportPdf({
  required DietitianReport report,
  required AppLocalizations l10n,
  required ByteData regular,
  required ByteData bold,
  required DateTime createdAt,
}) {
  final locale = l10n.localeName;
  final rtl = locale.startsWith('ar');
  String whole(num value) => NumberFormat.decimalPatternDigits(
    locale: locale,
    decimalDigits: 0,
  ).format(value);
  String fixed(num value, int digits) => NumberFormat.decimalPatternDigits(
    locale: locale,
    decimalDigits: digits,
  ).format(value);
  String date(DateTime value) =>
      (DateFormat.yMMMd(locale)..useNativeDigits = false).format(value);
  String kg(double value) => l10n.weightKgValue(fixed(value, 1));
  // Words instead of a sign: a leading minus moves to the wrong side in RTL.
  String signedKg(double value) => value < 0
      ? l10n.reportWeightDown(kg(value.abs()))
      : (value > 0 ? l10n.reportWeightUp(kg(value)) : kg(0));

  final base = pw.ThemeData.withFont(
    base: pw.Font.ttf(regular),
    bold: pw.Font.ttf(bold),
  );
  // The PDF shaper has no GPOS positioning, so a final «ر» or «و» eats
  // part of the next space; wider word spacing keeps the words apart.
  final theme = base.copyWith(
    defaultTextStyle: base.defaultTextStyle.copyWith(
      wordSpacing: rtl ? 2.2 : 1,
    ),
  );
  const brand = PdfColor.fromInt(0xFF2E7D5B);
  const muted = PdfColors.grey700;

  pw.Widget heading(String text) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 14, bottom: 6),
    child: pw.Text(
      text,
      style: const pw.TextStyle(
        fontSize: 13,
        fontWeight: pw.FontWeight.bold,
        color: brand,
      ),
    ),
  );
  pw.Widget line(String text, {PdfColor? color, double size = 10.5}) =>
      pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 3),
        child: pw.Text(
          text,
          style: pw.TextStyle(fontSize: size, color: color),
        ),
      );
  // TableHelper lays columns out left to right; RTL starts from the right.
  List<String> ordered(List<String> cells) =>
      rtl ? cells.reversed.toList() : cells;
  pw.Widget table(List<String> header, List<List<String>> rows) =>
      pw.TableHelper.fromTextArray(
        headers: ordered(header),
        data: <List<String>>[for (final row in rows) ordered(row)],
        headerStyle: const pw.TextStyle(
          fontWeight: pw.FontWeight.bold,
          fontSize: 10,
        ),
        cellStyle: const pw.TextStyle(fontSize: 10),
        headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
        cellAlignment: rtl ? pw.Alignment.centerRight : pw.Alignment.centerLeft,
        headerAlignment: rtl
            ? pw.Alignment.centerRight
            : pw.Alignment.centerLeft,
        border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
      );
  List<List<String>> categoryRows(Map<ReadingCategory, int> counts) =>
      <List<String>>[
        for (final category in ReadingCategory.values)
          if (counts[category] case final int count)
            <String>[categoryLabel(l10n, category), whole(count)],
      ];
  List<String> nutrientRow(String label, NutrientMean value, int digits) =>
      <String>[
        label,
        value.mean == null ? '—' : fixed(value.mean!, digits),
        whole(value.known),
        whole(value.unknown),
      ];

  final profile = report.profile;
  final goal = switch (profile.goalType) {
    'LOSE' => l10n.onbGoalLose,
    'GAIN' => l10n.onbGoalGain,
    _ => l10n.onbGoalMaintain,
  };
  final sex = switch (profile.sex) {
    'MALE' => l10n.reportMale,
    'FEMALE' => l10n.reportFemale,
    _ => '—',
  };

  final document = pw.Document(
    title: l10n.reportTitle,
    creator: 'NutriGuideAI',
    theme: theme,
  );
  document.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      textDirection: rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
      margin: const pw.EdgeInsets.all(32),
      footer: (pw.Context context) => pw.Container(
        alignment: rtl ? pw.Alignment.centerLeft : pw.Alignment.centerRight,
        child: pw.Text(
          '${context.pageNumber} / ${context.pagesCount}',
          style: const pw.TextStyle(fontSize: 9, color: muted),
        ),
      ),
      build: (pw.Context context) => <pw.Widget>[
        pw.Text(
          l10n.reportTitle,
          style: const pw.TextStyle(
            fontSize: 20,
            fontWeight: pw.FontWeight.bold,
            color: brand,
          ),
        ),
        pw.SizedBox(height: 4),
        line(
          l10n.reportPeriod(
            whole(report.periodDays),
            date(report.from),
            date(report.to),
          ),
        ),
        line(l10n.reportGenerated(date(createdAt)), color: muted, size: 9),
        line(l10n.reportDisclaimer, color: muted, size: 9),
        heading(l10n.reportProfile),
        table(
          <String>[l10n.reportItem, ''],
          <List<String>>[
            <String>[l10n.reportGoal, goal],
            <String>[
              l10n.reportConditions,
              profile.conditions.isEmpty
                  ? l10n.reportNone
                  : profile.conditions.join('، '),
            ],
            <String>[l10n.reportSex, sex],
            <String>[
              l10n.reportHeight,
              profile.heightCm == null ? '—' : '${whole(profile.heightCm!)} cm',
            ],
            <String>[
              l10n.reportTarget,
              profile.targetKcal == null ? '—' : whole(profile.targetKcal!),
            ],
          ],
        ),
        heading(l10n.reportWeight),
        if (report.weights.isEmpty)
          line(l10n.reportNoData)
        else ...<pw.Widget>[
          line(
            l10n.reportWeightLine(
              report.weightChangeKg == null
                  ? '—'
                  : signedKg(report.weightChangeKg!),
              whole(report.weights.length),
              kg(report.weights.first.kg),
              kg(report.weights.last.kg),
            ),
          ),
          if (report.weights.length >= 2) _weightChart(report, brand),
        ],
        heading(l10n.reportBp),
        if (report.bpCount == 0)
          line(l10n.reportNoData)
        else ...<pw.Widget>[
          line(
            l10n.reportBpLine(
              whole(report.bpCount),
              whole(report.meanDiastolic!),
              whole(report.meanSystolic!),
            ),
          ),
          table(<String>[
            l10n.reportCategory,
            l10n.reportCount,
          ], categoryRows(report.bpCategories)),
        ],
        heading(l10n.reportGlucose),
        if (report.glucoseCount == 0)
          line(l10n.reportNoData)
        else ...<pw.Widget>[
          line(
            l10n.reportGlucoseLine(
              whole(report.glucoseCount),
              whole(report.meanGlucose!),
            ),
          ),
          if (report.meanFastingGlucose != null)
            line(l10n.reportFastingLine(whole(report.meanFastingGlucose!))),
          table(<String>[
            l10n.reportCategory,
            l10n.reportCount,
          ], categoryRows(report.glucoseCategories)),
        ],
        heading(l10n.reportAdherence),
        if (report.loggedDays == 0)
          line(l10n.reportNoData)
        else
          line(
            l10n.reportAdherenceLine(
              whole(report.achievedDays),
              whole(report.loggedDays),
              whole(report.notAchievedDays),
              whole(report.partialDays),
              whole((report.adherenceRate! * 100).round()),
            ),
          ),
        heading(l10n.reportNutrients),
        if (report.loggedDays == 0)
          line(l10n.reportNoData)
        else ...<pw.Widget>[
          table(
            <String>[
              l10n.reportItem,
              l10n.reportMean,
              l10n.reportKnownDays,
              l10n.reportUnknownDays,
            ],
            <List<String>>[
              nutrientRow(l10n.reportEnergy, report.energy, 0),
              <String>[
                l10n.reportTargetMean,
                report.meanTargetKcal == null
                    ? '—'
                    : whole(report.meanTargetKcal!),
                '',
                '',
              ],
              nutrientRow(
                l10n.reportSalt,
                NutrientMean(
                  mean: report.sodium.mean == null
                      ? null
                      : report.sodium.mean! * 2.5 / 1000,
                  known: report.sodium.known,
                  unknown: report.sodium.unknown,
                ),
                1,
              ),
              nutrientRow(l10n.reportSodium, report.sodium, 0),
              nutrientRow(l10n.reportSugars, report.sugars, 1),
              nutrientRow(l10n.reportSatFat, report.saturatedFat, 1),
              nutrientRow(l10n.reportFiber, report.fiber, 1),
            ],
          ),
          pw.SizedBox(height: 4),
          line(l10n.reportUnknownNote, color: muted, size: 9),
        ],
        heading(l10n.reportTopMeals),
        if (report.topMeals.isEmpty)
          line(l10n.reportNoData)
        else
          for (final (name, count) in report.topMeals)
            line('• $name: ${l10n.reportTimes(whole(count))}'),
        if (report.lessonsCompleted != null) ...<pw.Widget>[
          pw.SizedBox(height: 8),
          line(l10n.reportLessons(whole(report.lessonsCompleted!))),
        ],
        pw.SizedBox(height: 14),
        line(l10n.reportSources, color: muted, size: 8.5),
      ],
    ),
  );
  return document.save();
}

/// Weight over the period, time from left to right in both languages, like
/// the axis of a paper chart.
pw.Widget _weightChart(DietitianReport report, PdfColor color) {
  final first = report.weights.first.day;
  final days = math.max(1, report.weights.last.day.difference(first).inDays);
  final values = report.weights.map((w) => w.kg).toList();
  final low = (values.reduce(math.min) - 1).floorToDouble();
  final high = (values.reduce(math.max) + 1).ceilToDouble();
  final step = math.max(1, ((high - low) / 4).ceil()).toDouble();
  return pw.Directionality(
    textDirection: pw.TextDirection.ltr,
    child: pw.SizedBox(
      height: 150,
      child: pw.Chart(
        grid: pw.CartesianGrid(
          xAxis: pw.FixedAxis<num>(
            <num>[0, days / 2, days],
            format: (v) {
              final day = first.add(Duration(days: v.round()));
              return '${day.day}/${day.month}';
            },
            textStyle: const pw.TextStyle(fontSize: 8),
          ),
          yAxis: pw.FixedAxis<num>(
            <num>[for (var value = low; value <= high; value += step) value],
            format: (v) => v.toStringAsFixed(0),
            divisions: true,
            textStyle: const pw.TextStyle(fontSize: 8),
          ),
        ),
        datasets: <pw.Dataset>[
          pw.LineDataSet(
            drawPoints: true,
            pointSize: 2,
            color: color,
            lineWidth: 1.5,
            data: <pw.PointChartValue>[
              for (final weight in report.weights)
                pw.PointChartValue(
                  weight.day.difference(first).inDays.toDouble(),
                  weight.kg,
                ),
            ],
          ),
        ],
      ),
    ),
  );
}
