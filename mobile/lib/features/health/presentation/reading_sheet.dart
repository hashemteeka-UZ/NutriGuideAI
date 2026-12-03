import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/motion.dart';
import '../../../core/ui/kit.dart';
import '../../../core/ui/motion.dart';
import '../../plan/data/plan_providers.dart';
import '../../profile/presentation/widgets/wheel_picker.dart';
import '../data/health_providers.dart';
import '../domain/reading.dart';
import 'reading_labels.dart';

/// Adds a reading of [kind], or edits [initial].
Future<void> showReadingSheet(
  BuildContext context, {
  ReadingKind kind = ReadingKind.bloodPressure,
  HealthReading? initial,
}) {
  return showAppSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (BuildContext context) =>
        ReadingSheet(kind: initial?.kind ?? kind, initial: initial),
  );
}

class ReadingSheet extends ConsumerStatefulWidget {
  const ReadingSheet({required this.kind, this.initial, super.key});

  final ReadingKind kind;
  final HealthReading? initial;

  @override
  ConsumerState<ReadingSheet> createState() => _ReadingSheetState();
}

class _ReadingSheetState extends ConsumerState<ReadingSheet> {
  late ReadingKind _kind;
  late int _systolic;
  late int _diastolic;
  int? _pulse;
  late int _glucose;
  late GlucoseContext _context;
  late DateTime _at;
  var _busy = false;
  String? _problem;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _kind = widget.kind;
    // Inside the normal range, so a fresh sheet never opens on a warning.
    _systolic = initial?.systolic ?? 115;
    _diastolic = initial?.diastolic ?? 75;
    _pulse = initial?.pulse;
    _glucose = initial?.glucoseMgdl ?? 100;
    _context = initial?.glucoseContext ?? GlucoseContext.fasting;
    _at = initial?.measuredAt ?? ref.read(planClockProvider)();
  }

  ReadingDraft get _draft => _kind == ReadingKind.bloodPressure
      ? ReadingDraft.bloodPressure(
          systolic: _systolic,
          diastolic: _diastolic,
          pulse: _pulse,
          measuredAt: _at,
          note: widget.initial?.note,
        )
      : ReadingDraft.glucose(
          glucoseMgdl: _glucose,
          glucoseContext: _context,
          measuredAt: _at,
          note: widget.initial?.note,
        );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final editing = widget.initial != null;
    final draft = _draft;
    final valid = draft.problem(ref.read(planClockProvider)()) == null;
    final verdict = valid ? draft.classify() : null;
    return SafeArea(
      child: SingleChildScrollView(
        key: const Key('reading-sheet'),
        padding: EdgeInsetsDirectional.fromSTEB(
          16,
          12,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              editing ? l10n.readingSheetEdit : l10n.readingSheetAdd,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (!editing) ...<Widget>[
              const SizedBox(height: 12),
              Center(
                child: SegToggle<ReadingKind>(
                  key: const Key('reading-kind'),
                  options: <(ReadingKind, String)>[
                    (ReadingKind.bloodPressure, l10n.healthBp),
                    (ReadingKind.glucose, l10n.healthGlucose),
                  ],
                  value: _kind,
                  onChanged: (ReadingKind kind) => setState(() {
                    _kind = kind;
                    _problem = null;
                  }),
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (_kind == ReadingKind.bloodPressure)
              _pressureWheels(l10n)
            else
              _glucoseInput(l10n),
            const SizedBox(height: 12),
            AnimatedSwitcher(
              duration: animationsEnabled(context)
                  ? const Duration(milliseconds: 200)
                  : Duration.zero,
              child: verdict == null
                  ? const SizedBox.shrink()
                  : Column(
                      key: ValueKey<ReadingCategory>(verdict.category),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Center(child: CategoryPill(category: verdict.category)),
                        if (verdict.urgent) ...<Widget>[
                          const SizedBox(height: 10),
                          const UrgentBanner(),
                        ],
                      ],
                    ),
            ),
            const SizedBox(height: 12),
            _TimeRow(at: _at, onPick: _pickTime),
            if (_problem != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _problemText(l10n, _problem!),
                key: const Key('reading-problem'),
                style: TextStyle(color: colors.danger, fontSize: 15),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('reading-save'),
              style: FilledButton.styleFrom(minimumSize: const Size(48, 52)),
              onPressed: _busy ? null : () => unawaited(_save()),
              child: Text(l10n.readingSave),
            ),
            if (editing)
              TextButton.icon(
                key: const Key('reading-delete'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  foregroundColor: colors.danger,
                ),
                onPressed: _busy ? null : () => unawaited(_delete()),
                icon: const Icon(Icons.delete_outline),
                label: Text(l10n.readingDelete),
              ),
          ],
        ),
      ),
    );
  }

  Widget _pressureWheels(AppLocalizations l10n) {
    final colors = context.appColors;
    final withPulse = _pulse != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: _LabeledWheel(
                key: const Key('wheel-systolic'),
                label: l10n.readingSystolic,
                min: systolicMin,
                max: systolicMax,
                value: _systolic,
                onChanged: (int v) => setState(() => _systolic = v),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 24),
              child: Text(
                '/',
                style: TextStyle(fontSize: 28, color: colors.fg3),
              ),
            ),
            Expanded(
              child: _LabeledWheel(
                key: const Key('wheel-diastolic'),
                label: l10n.readingDiastolic,
                min: diastolicMin,
                max: diastolicMax,
                value: _diastolic,
                onChanged: (int v) => setState(() => _diastolic = v),
              ),
            ),
            if (withPulse)
              Expanded(
                child: _LabeledWheel(
                  key: const Key('wheel-pulse'),
                  label: l10n.readingPulse,
                  min: pulseMin,
                  max: pulseMax,
                  value: _pulse!,
                  onChanged: (int v) => setState(() => _pulse = v),
                ),
              ),
          ],
        ),
        Text(
          l10n.readingUnitMmhg,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 15, color: colors.fg3),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            key: const Key('reading-pulse-toggle'),
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () => setState(() => _pulse = withPulse ? null : 72),
            icon: Icon(withPulse ? Icons.remove : Icons.favorite_border),
            label: Text(
              withPulse ? l10n.readingPulseRemove : l10n.readingPulseAdd,
            ),
          ),
        ),
      ],
    );
  }

  Widget _glucoseInput(AppLocalizations l10n) {
    final colors = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _LabeledWheel(
          key: const Key('wheel-glucose'),
          label: l10n.readingGlucose,
          min: glucoseMin,
          max: glucoseMax,
          value: _glucose,
          onChanged: (int v) => setState(() => _glucose = v),
        ),
        Text(
          l10n.readingUnitMgdl,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 15, color: colors.fg3),
        ),
        const SizedBox(height: 10),
        Text(
          l10n.readingContext,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final option in GlucoseContext.values)
              ChoiceChip(
                key: Key('ctx-${option.wire}'),
                label: Text(contextLabel(l10n, option)),
                labelStyle: const TextStyle(fontSize: 15),
                materialTapTargetSize: MaterialTapTargetSize.padded,
                selected: _context == option,
                onSelected: (_) => setState(() => _context = option),
              ),
          ],
        ),
      ],
    );
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_at),
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() {
      _at = DateTime(_at.year, _at.month, _at.day, picked.hour, picked.minute);
      _problem = null;
    });
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final repository = ref.read(healthRepositoryProvider);
    final draft = _draft;
    final problem = draft.problem(ref.read(planClockProvider)());
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    setState(() => _busy = true);
    final initial = widget.initial;
    try {
      if (initial == null) {
        await repository.add(draft);
      } else {
        await repository.edit(initial.clientUuid, draft);
      }
    } on HealthException catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _problem = error.code;
        });
      }
      return;
    }
    navigator.pop();
    messenger.showSnackBar(SnackBar(content: Text(l10n.readingSaved)));
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    await ref.read(healthRepositoryProvider).delete(widget.initial!.clientUuid);
    navigator.pop();
    messenger.showSnackBar(SnackBar(content: Text(l10n.readingDeleted)));
  }

  String _problemText(AppLocalizations l10n, String code) {
    return switch (code) {
      'SYSTOLIC_NOT_ABOVE' => l10n.readingErrorSystolic,
      'FUTURE' => l10n.readingErrorFuture,
      _ => l10n.readingErrorRange,
    };
  }
}

class _LabeledWheel extends StatelessWidget {
  const _LabeledWheel({
    required this.label,
    required this.min,
    required this.max,
    required this.value,
    required this.onChanged,
    super.key,
  });

  final String label;
  final int min;
  final int max;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Column(
      children: <Widget>[
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 15, color: colors.fg2),
        ),
        NumberWheel(
          min: min.toDouble(),
          max: max.toDouble(),
          step: 1,
          value: value.toDouble(),
          semanticLabel: label,
          onChanged: (double next) => onChanged(next.round()),
        ),
      ],
    );
  }
}

class _TimeRow extends StatelessWidget {
  const _TimeRow({required this.at, required this.onPick});

  final DateTime at;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    return AppCard(
      key: const Key('reading-time'),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 14, 12),
      onTap: onPick,
      child: Row(
        children: <Widget>[
          Icon(Icons.schedule, color: colors.brand),
          const SizedBox(width: 10),
          Text(
            l10n.readingTime,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          const Spacer(),
          Flexible(
            flex: 3,
            child: Text(
              formatReadingTime(context, at),
              textAlign: TextAlign.end,
              style: colors.numeric.copyWith(fontSize: 15, color: colors.fg2),
            ),
          ),
        ],
      ),
    );
  }
}
