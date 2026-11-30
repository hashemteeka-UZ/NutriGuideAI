import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nutriguide/core/db/app_database.dart';
import 'package:nutriguide/core/l10n/app_localizations.dart';
import 'package:nutriguide/features/health/domain/reading.dart';
import 'package:nutriguide/features/report/data/report_source.dart';
import 'package:nutriguide/features/report/domain/report.dart';
import 'package:nutriguide/features/report/presentation/report_pdf.dart';
import 'package:nutriguide/features/report/presentation/report_screen.dart';

import '../../support/pump_screen.dart';

const _profile = ReportProfile(
  goalType: 'LOSE',
  conditions: <String>['ضغط الدم', 'السكري'],
  sex: 'MALE',
  heightCm: 175,
  targetKcal: 1800,
);

ReportInputs _inputs() {
  final from = DateTime(2026, 10, 22);
  final to = DateTime(2026, 11, 20);
  return ReportInputs(
    from: from,
    to: to,
    profile: _profile,
    weights: <ReportWeight>[
      ReportWeight(DateTime(2026, 10, 1), 95), // before the period
      ReportWeight(DateTime(2026, 10, 25), 90),
      ReportWeight(DateTime(2026, 11, 5), 89.4),
      ReportWeight(DateTime(2026, 11, 19), 88.6),
    ],
    readings: <ReportReading>[
      ReportReading(
        kind: ReadingKind.bloodPressure,
        category: ReadingCategory.bpStage1,
        measuredAt: DateTime(2026, 11, 1, 8),
        systolic: 134,
        diastolic: 86,
      ),
      ReportReading(
        kind: ReadingKind.bloodPressure,
        category: ReadingCategory.bpElevated,
        measuredAt: DateTime(2026, 11, 2, 8),
        systolic: 124,
        diastolic: 78,
      ),
      ReportReading(
        kind: ReadingKind.glucose,
        category: ReadingCategory.glucoseInTarget,
        measuredAt: DateTime(2026, 11, 3, 7),
        glucoseMgdl: 110,
        glucoseContext: GlucoseContext.fasting,
      ),
      ReportReading(
        kind: ReadingKind.glucose,
        category: ReadingCategory.glucoseAboveTarget,
        measuredAt: DateTime(2026, 11, 3, 15),
        glucoseMgdl: 190,
        glucoseContext: GlucoseContext.afterMeal2h,
      ),
    ],
    days: <ReportDay>[
      ReportDay(
        day: DateTime(2026, 11, 1),
        logCount: 3,
        status: 'ACHIEVED',
        kcal: 1750,
        targetKcal: 1800,
        sodiumMg: 1900,
        sugarsG: 30,
        saturatedFatG: 12,
        fiberG: 25,
      ),
      ReportDay(
        day: DateTime(2026, 11, 2),
        logCount: 2,
        status: 'PARTIAL',
        kcal: 1500,
        targetKcal: 1800,
        sugarsG: 40,
        saturatedFatG: 14,
        fiberG: 20,
      ), // sodium unknown that day
      ReportDay(day: DateTime(2026, 11, 3), logCount: 0, targetKcal: 1800),
    ],
    mealNames: <String>['شكشوكة', 'سلطة', 'شكشوكة', 'عدس', 'شكشوكة', 'سلطة'],
  );
}

Future<(ByteData, ByteData)> _fonts() async {
  ByteData load(String name) =>
      ByteData.sublistView(File('assets/fonts/$name').readAsBytesSync());
  return (
    load('IBMPlexSansArabic-Regular.ttf'),
    load('IBMPlexSansArabic-Bold.ttf'),
  );
}

void main() {
  setUpAll(initializeDateFormatting);

  test('assembly keeps the period, means, categories and unknown days', () {
    final report = assembleReport(_inputs());

    expect(report.periodDays, 30);
    expect(report.weights.map((w) => w.kg), <double>[90, 89.4, 88.6]);
    expect(report.weightChangeKg, closeTo(-1.4, 1e-9));
    expect(report.bpCount, 2);
    expect(report.meanSystolic, 129);
    expect(report.meanDiastolic, 82);
    expect(report.bpCategories, <ReadingCategory, int>{
      ReadingCategory.bpStage1: 1,
      ReadingCategory.bpElevated: 1,
    });
    expect(report.glucoseCount, 2);
    expect(report.meanGlucose, 150);
    expect(report.meanFastingGlucose, 110);
    // A day without logs is not a logged day.
    expect(report.loggedDays, 2);
    expect(report.adherenceRate, 0.5);
    expect(report.energy.mean, 1625);
    // Sodium is unknown on one logged day: it is not averaged as zero.
    expect(report.sodium.mean, 1900);
    expect((report.sodium.known, report.sodium.unknown), (1, 1));
    expect(report.topMeals.first, ('شكشوكة', 3));
    expect(report.topMeals[1], ('سلطة', 2));
  });

  test('an empty period has no means and no rate', () {
    final report = assembleReport(
      ReportInputs(
        from: DateTime(2026, 11, 1),
        to: DateTime(2026, 11, 30),
        profile: _profile,
        weights: const <ReportWeight>[],
        readings: const <ReportReading>[],
        days: const <ReportDay>[],
        mealNames: const <String>[],
      ),
    );
    expect(report.adherenceRate, isNull);
    expect(report.meanSystolic, isNull);
    expect(report.energy.mean, isNull);
    expect(report.weightChangeKg, isNull);
  });

  for (final locale in <String>['ar', 'en']) {
    test('the PDF builds with the embedded font ($locale)', () async {
      final (regular, bold) = await _fonts();
      final l10n = lookupAppLocalizations(Locale(locale));
      for (final inputs in <ReportInputs>[
        _inputs(),
        ReportInputs(
          from: DateTime(2026, 11, 1),
          to: DateTime(2026, 11, 30),
          profile: const ReportProfile(goalType: 'MAINTAIN', conditions: []),
          weights: const <ReportWeight>[],
          readings: const <ReportReading>[],
          days: const <ReportDay>[],
          mealNames: const <String>[],
        ),
      ]) {
        final bytes = await buildReportPdf(
          report: assembleReport(inputs),
          l10n: l10n,
          regular: regular,
          bold: bold,
          createdAt: DateTime(2026, 11, 20),
        );
        expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
        expect(bytes.length, greaterThan(5000));
      }
    });
  }

  test('the source reads only confirmed logs and live readings', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    await database
        .into(database.weights)
        .insert(
          WeightsCompanion.insert(
            measuredOn: '2026-11-10',
            weightKg: 88,
            updatedAt: DateTime.utc(2026, 11, 10),
            state: 'CONFIRMED',
          ),
        );
    for (final (uuid, state) in <(String, String)>[
      ('a', 'CONFIRMED'),
      ('b', 'DELETING'),
    ]) {
      await database
          .into(database.consumptionLogs)
          .insert(
            ConsumptionLogsCompanion.insert(
              clientUuid: uuid,
              kind: 'MEAL',
              logDate: '2026-11-10',
              consumedAt: DateTime.utc(2026, 11, 10, 12),
              name: const Value('عدس'),
              state: state,
            ),
          );
    }
    final inputs = await ReportSource(database).load(
      from: DateTime(2026, 11, 1),
      to: DateTime(2026, 11, 30),
      profile: _profile,
    );
    expect(inputs.weights.single.kg, 88);
    expect(inputs.mealNames, <String>['عدس']);
  });

  testWidgets('the screen previews the period and shares one PDF', (
    WidgetTester tester,
  ) async {
    final shared = <String>[];
    final (regular, bold) = await _fonts();
    await pumpScreen(
      tester,
      const ReportScreen(),
      overrides: [
        reportInputsProvider.overrideWith((ref, int days) async => _inputs()),
        reportFontsProvider.overrideWith((ref) async => (regular, bold)),
        reportShareProvider.overrideWithValue((
          Uint8List bytes,
          String filename,
        ) async {
          shared.add(filename);
        }),
      ],
    );

    final preview = tester.widget<Text>(
      find.byKey(const Key('report-preview')),
    );
    expect(preview.data, contains('2 يومًا مسجّلًا'));
    expect(find.textContaining('لا يُرفع إلى أي خادم'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('report-share')));
      await Future<void>.delayed(const Duration(seconds: 2));
    });
    await tester.pumpAndSettle();
    expect(shared, <String>['nutriguide-report-2026-11-20.pdf']);
  });

  testWidgets('the screen fits 320x640 in English dark', (
    WidgetTester tester,
  ) async {
    await pumpScreen(
      tester,
      const ReportScreen(),
      locale: const Locale('en'),
      logicalSize: const Size(320, 640),
      overrides: [
        reportInputsProvider.overrideWith((ref, int days) async => _inputs()),
      ],
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Create and share the report'), findsOneWidget);
  });
}
