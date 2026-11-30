import '../../plan/domain/plan.dart';

/// Ramadan mode (v2). The server plans suhoor as BREAKFAST and iftar as
/// DINNER; the times below stay on the phone.
class RamadanSettings {
  const RamadanSettings({
    this.enabled = false,
    this.suhoorMinutes = defaultSuhoorMinutes,
    this.iftarMinutes = defaultIftarMinutes,
  });

  final bool enabled;

  /// Minutes after midnight.
  final int suhoorMinutes;
  final int iftarMinutes;

  RamadanSettings copyWith({
    bool? enabled,
    int? suhoorMinutes,
    int? iftarMinutes,
  }) => RamadanSettings(
    enabled: enabled ?? this.enabled,
    suhoorMinutes: suhoorMinutes ?? this.suhoorMinutes,
    iftarMinutes: iftarMinutes ?? this.iftarMinutes,
  );

  @override
  bool operator ==(Object other) =>
      other is RamadanSettings &&
      other.enabled == enabled &&
      other.suhoorMinutes == suhoorMinutes &&
      other.iftarMinutes == iftarMinutes;

  @override
  int get hashCode => Object.hash(enabled, suhoorMinutes, iftarMinutes);
}

const defaultSuhoorMinutes = 4 * 60;
const defaultIftarMinutes = 18 * 60;

/// The one snack comes this long after iftar.
const ramadanSnackAfterIftar = 150;

/// Water reminders start this long after iftar, then every [ramadanWaterEvery]
/// minutes while it is still before suhoor; at most [ramadanWaterMax].
const ramadanWaterFirst = 30;
const ramadanWaterEvery = 90;
const ramadanWaterMax = 7;

/// Meal starts for the plan screen and the meal reminders.
Map<String, int> ramadanMealStarts(RamadanSettings settings) => <String, int>{
  'BREAKFAST': settings.suhoorMinutes,
  'DINNER': settings.iftarMinutes,
  'SNACK': _wrap(settings.iftarMinutes + ramadanSnackAfterIftar),
};

/// Water reminder times between iftar and suhoor (the non-fasting hours).
List<int> ramadanWaterMinutes(RamadanSettings settings) {
  final night = _wrap(settings.suhoorMinutes - settings.iftarMinutes);
  return <int>[
    for (
      var offset = ramadanWaterFirst;
      offset < night;
      offset += ramadanWaterEvery
    )
      _wrap(settings.iftarMinutes + offset),
  ].take(ramadanWaterMax).toList();
}

/// The windows of a Ramadan day: suhoor 30 minutes, iftar an hour, the
/// snack 30 minutes, each from its start in [ramadanMealStarts].
List<MealWindowSpan> ramadanWindows(String date, RamadanSettings settings) {
  const lengths = <String, int>{'BREAKFAST': 30, 'DINNER': 60, 'SNACK': 30};
  return <MealWindowSpan>[
    for (final MapEntry(key: slot, value: start) in ramadanMealStarts(
      settings,
    ).entries)
      MealWindowSpan(
        date: date,
        slot: slot,
        start: _clock(start),
        end: _clock(start + lengths[slot]!),
      ),
  ];
}

String _clock(int minutes) {
  final wrapped = _wrap(minutes);
  return '${(wrapped ~/ 60).toString().padLeft(2, '0')}:'
      '${(wrapped % 60).toString().padLeft(2, '0')}';
}

int _wrap(int minutes) {
  final wrapped = minutes % 1440;
  return wrapped < 0 ? wrapped + 1440 : wrapped;
}
