/// Domain models for date-based schedules. Kept separate from the legacy
/// weekday model so existing user data remains readable during migration.
enum ScheduleMode { planned, onDemand, hybrid }
enum ScheduledDayKind { work, dayOff, unplanned }
enum ContractLoadKind { perDate, weekly, monthly, cycle }
enum SchedulePreset { fiveByTwo, sixByOne, fourByThree, twelveByThirtySix }

/// A continuous work period represented as minutes from the scheduled date's
/// midnight. endDayOffset=1 supports a period ending on the following day.
class WorkPeriod {
  const WorkPeriod({
    required this.startMinute,
    required this.endMinute,
    this.endDayOffset = 0,
  })  : assert(startMinute >= 0 && startMinute < 1440),
        assert(endMinute >= 0 && endMinute < 1440),
        assert(endDayOffset >= 0 && endDayOffset <= 1);

  final int startMinute;
  final int endMinute;
  final int endDayOffset;

  int get durationMinutes {
    final end = endMinute + endDayOffset * 1440;
    return end > startMinute ? end - startMinute : 0;
  }

  Map<String, Object?> toJson() => {
        'startMinute': startMinute,
        'endMinute': endMinute,
        'endDayOffset': endDayOffset,
      };

  factory WorkPeriod.fromJson(Map<String, dynamic> json) => WorkPeriod(
        startMinute: json['startMinute'] as int,
        endMinute: json['endMinute'] as int,
        endDayOffset: json['endDayOffset'] as int? ?? 0,
      );
}

/// One day may contain several work periods. Gaps between periods are breaks;
/// therefore multiple breaks of different lengths are supported naturally.
class DaySchedule {
  const DaySchedule({
    required this.kind,
    this.periods = const [],
    this.expectedWorkMinutes,
  });

  final ScheduledDayKind kind;
  final List<WorkPeriod> periods;
  /// Optional explicit duration. When absent, periods are summed.
  final int? expectedWorkMinutes;

  int? get expectedMinutes {
    if (kind != ScheduledDayKind.work) return 0;
    if (expectedWorkMinutes != null) return expectedWorkMinutes;
    if (periods.isEmpty) return null;
    return periods.fold<int>(0, (sum, period) => sum + period.durationMinutes);
  }

  Map<String, Object?> toJson() => {
        'kind': kind.name,
        'periods': periods.map((period) => period.toJson()).toList(),
        'expectedWorkMinutes': expectedWorkMinutes,
      };

  factory DaySchedule.fromJson(Map<String, dynamic> json) => DaySchedule(
        kind: ScheduledDayKind.values.firstWhere(
          (value) => value.name == json['kind'],
          orElse: () => ScheduledDayKind.unplanned,
        ),
        periods: (json['periods'] as List<dynamic>? ?? [])
            .map((item) => WorkPeriod.fromJson(item as Map<String, dynamic>))
            .toList(),
        expectedWorkMinutes: json['expectedWorkMinutes'] as int?,
      );
}

class DateSchedule {
  DateSchedule({required DateTime date, required this.schedule})
      : date = DateTime(date.year, date.month, date.day);

  final DateTime date;
  final DaySchedule schedule;

  String get key =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  Map<String, Object?> toJson() => {'date': date.toIso8601String(), 'schedule': schedule.toJson()};

  factory DateSchedule.fromJson(Map<String, dynamic> json) => DateSchedule(
        date: DateTime.parse(json['date'] as String),
        schedule: DaySchedule.fromJson(json['schedule'] as Map<String, dynamic>),
      );
}

/// Repeating cycle anchored to a calendar date. The first pattern item belongs
/// to anchorDate; subsequent dates wrap through the pattern.
class ScheduleCycle {
  factory ScheduleCycle.fromPreset({
    required DateTime anchorDate,
    required SchedulePreset preset,
    int? workMinutes,
  }) {
    final (workDays, restDays, defaultMinutes) = switch (preset) {
      SchedulePreset.fiveByTwo => (5, 2, 8 * 60),
      SchedulePreset.sixByOne => (6, 1, 8 * 60),
      SchedulePreset.fourByThree => (4, 3, 8 * 60),
      SchedulePreset.twelveByThirtySix => (1, 1, 12 * 60),
    };
    final duration = workMinutes ?? defaultMinutes;
    if (duration <= 0) {
      throw ArgumentError.value(duration, 'workMinutes', 'must be positive');
    }
    return ScheduleCycle(
      anchorDate: anchorDate,
      pattern: [
        for (var i = 0; i < workDays + restDays; i++)
          if (i < workDays)
            DaySchedule(
              kind: ScheduledDayKind.work,
              expectedWorkMinutes: duration,
            )
          else
            const DaySchedule(kind: ScheduledDayKind.dayOff),
      ],
    );
  }

  ScheduleCycle({
    required DateTime anchorDate,
    required this.pattern,
  }) : anchorDate = DateTime(anchorDate.year, anchorDate.month, anchorDate.day) {
    if (pattern.isEmpty) {
      throw ArgumentError.value(pattern, 'pattern', 'must not be empty');
    }
  }

  final DateTime anchorDate;
  final List<DaySchedule> pattern;

  int get cycleDays => pattern.length;

  DaySchedule scheduleFor(DateTime date) {
    final day = DateTime.utc(date.year, date.month, date.day);
    final anchor = DateTime.utc(
      anchorDate.year,
      anchorDate.month,
      anchorDate.day,
    );
    final offset = day.difference(anchor).inDays;
    final index = ((offset % pattern.length) + pattern.length) % pattern.length;
    return pattern[index];
  }

  Map<String, Object?> toJson() => {
        'anchorDate': anchorDate.toIso8601String(),
        'pattern': pattern.map((item) => item.toJson()).toList(),
      };

  factory ScheduleCycle.fromJson(Map<String, dynamic> json) => ScheduleCycle(
        anchorDate: DateTime.parse(json['anchorDate'] as String),
        pattern: (json['pattern'] as List<dynamic>)
            .map((item) => DaySchedule.fromJson(item as Map<String, dynamic>))
            .toList(),
      );
}

class ContractLoad {
  const ContractLoad({
    required this.kind,
    required this.minutes,
    this.cycleDays,
    this.effectiveFrom,
  }) : assert(minutes >= 0);

  final ContractLoadKind kind;
  final int minutes;
  final int? cycleDays;
  final DateTime? effectiveFrom;

  Map<String, Object?> toJson() => {
        'kind': kind.name,
        'minutes': minutes,
        'cycleDays': cycleDays,
        'effectiveFrom': effectiveFrom?.toIso8601String(),
      };

  factory ContractLoad.fromJson(Map<String, dynamic> json) => ContractLoad(
        kind: ContractLoadKind.values.firstWhere(
          (value) => value.name == json['kind'],
          orElse: () => ContractLoadKind.perDate,
        ),
        minutes: json['minutes'] as int,
        cycleDays: json['cycleDays'] as int?,
        effectiveFrom: json['effectiveFrom'] == null
            ? null
            : DateTime.parse(json['effectiveFrom'] as String),
      );
}

class FlexibleSchedule {
  FlexibleSchedule({
    this.mode = ScheduleMode.onDemand,
    this.weekdayRules = const {},
    this.cycle,
    this.contractLoad,
    List<DateSchedule> dateOverrides = const [],
  }) : dateOverrides = {
          for (final item in dateOverrides) item.key: item.schedule,
        };

  final ScheduleMode mode;
  /// DateTime weekday numbers: Monday=1 through Sunday=7.
  final Map<int, DaySchedule> weekdayRules;
  final ScheduleCycle? cycle;
  final ContractLoad? contractLoad;
  /// Explicit date rules always override recurring rules.
  final Map<String, DaySchedule> dateOverrides;

  String dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  DaySchedule? dateOverrideFor(DateTime date) =>
      dateOverrides[dateKey(date)];

  DaySchedule? resolve(DateTime date) {
    final explicit = dateOverrideFor(date);
    if (explicit != null) return explicit;
    if (mode == ScheduleMode.onDemand) return null;
    final cyclic = cycle?.scheduleFor(date);
    if (cyclic != null) return cyclic;
    return weekdayRules[date.weekday];
  }

  FlexibleSchedule withDate(DateTime date, DaySchedule schedule) {
    final key = dateKey(date);
    return FlexibleSchedule(
      mode: mode,
      weekdayRules: weekdayRules,
      cycle: cycle,
      contractLoad: contractLoad,
      dateOverrides: [
        for (final entry in dateOverrides.entries)
          if (entry.key != key)
            DateSchedule(date: DateTime.parse(entry.key), schedule: entry.value),
        DateSchedule(date: date, schedule: schedule),
      ],
    );
  }

  Map<String, Object?> toJson() => {
        'mode': mode.name,
        'weekdayRules': {
          for (final entry in weekdayRules.entries)
            entry.key.toString(): entry.value.toJson(),
        },
        'cycle': cycle?.toJson(),
        'contractLoad': contractLoad?.toJson(),
        'dateOverrides': [
          for (final entry in dateOverrides.entries)
            {'date': entry.key, 'schedule': entry.value.toJson()},
        ],
      };

  factory FlexibleSchedule.fromJson(Map<String, dynamic> json) {
    final rules = <int, DaySchedule>{};
    final rawRules = json['weekdayRules'] as Map<String, dynamic>? ?? {};
    for (final entry in rawRules.entries) {
      rules[int.parse(entry.key)] =
          DaySchedule.fromJson(entry.value as Map<String, dynamic>);
    }
    final rawCycle = json['cycle'] as Map<String, dynamic>?;
    final rawLoad = json['contractLoad'] as Map<String, dynamic>?;
    return FlexibleSchedule(
      mode: ScheduleMode.values.firstWhere(
        (value) => value.name == json['mode'],
        orElse: () => ScheduleMode.onDemand,
      ),
      weekdayRules: rules,
      cycle: rawCycle == null ? null : ScheduleCycle.fromJson(rawCycle),
      contractLoad: rawLoad == null ? null : ContractLoad.fromJson(rawLoad),
      dateOverrides: (json['dateOverrides'] as List<dynamic>? ?? [])
          .map((item) => DateSchedule.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }
}
