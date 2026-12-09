import 'enums.dart';
import 'flexible_schedule_models.dart';

class TimeEntry {
  const TimeEntry({
    required this.id,
    required this.workDayId,
    required this.type,
    required this.dateTime,
    required this.createdAt,
    required this.updatedAt,
    this.origin = EntryOrigin.automatic,
    this.edited = false,
  });

  final String id;
  final String workDayId;
  final TimeEntryType type;
  final DateTime dateTime;
  final DateTime createdAt;
  final DateTime updatedAt;
  final EntryOrigin origin;
  final bool edited;

  TimeEntry copyWith({
    DateTime? dateTime,
    DateTime? updatedAt,
    EntryOrigin? origin,
    bool? edited,
  }) {
    return TimeEntry(
      id: id,
      workDayId: workDayId,
      type: type,
      dateTime: dateTime ?? this.dateTime,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      origin: origin ?? this.origin,
      edited: edited ?? this.edited,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'workDayId': workDayId,
    'type': type.name,
    'dateTime': dateTime.toIso8601String(),
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'origin': origin.name,
    'edited': edited,
  };

  factory TimeEntry.fromJson(Map<String, dynamic> json) => TimeEntry(
    id: json['id'] as String,
    workDayId: json['workDayId'] as String,
    type:
        TimeEntryType.fromName(json['type'] as String) ?? TimeEntryType.clockIn,
    dateTime: DateTime.parse(json['dateTime'] as String),
    createdAt: DateTime.parse(json['createdAt'] as String),
    updatedAt: DateTime.parse(json['updatedAt'] as String),
    origin: (json['origin'] as String?) == 'manual'
        ? EntryOrigin.manual
        : EntryOrigin.automatic,
    edited: json['edited'] as bool? ?? false,
  );
}

class WorkDay {
  WorkDay({
    required this.id,
    required this.date,
    required this.status,
    List<TimeEntry> entries = const [],
    this.note,
    this.expectedWork,
    this.expectedBreak,
    this.closedMonth = false,
    this.overtimeMark,
  }) : entries = List.unmodifiable(entries);

  final String id;
  final DateTime date;
  final DayStatusKind status;
  final List<TimeEntry> entries;
  final String? note;
  final Duration? expectedWork;
  final Duration? expectedBreak;
  final bool closedMonth;
  final OvertimeMark? overtimeMark;

  late final DateTime dateOnly = DateTime(date.year, date.month, date.day);

  List<TimeEntry> entriesOf(TimeEntryType type) =>
      chronologicalEntries.where((entry) => entry.type == type).toList();

  /// Returns the first occurrence for compatibility with legacy screens.
  TimeEntry? entryOf(TimeEntryType type) {
    for (final entry in chronologicalEntries) {
      if (entry.type == type) return entry;
    }
    return null;
  }

  TimeEntry? lastEntryOf(TimeEntryType type) {
    for (final entry in chronologicalEntries.reversed) {
      if (entry.type == type) return entry;
    }
    return null;
  }

  late final List<TimeEntry> chronologicalEntries = _sortEntries();

  List<TimeEntry> _sortEntries() {
    // Most days are already ordered, including ties in insertion order.
    for (var i = 1; i < entries.length; i++) {
      if (entries[i].dateTime.isBefore(entries[i - 1].dateTime)) {
        final indexed = entries.indexed.toList()
          ..sort((a, b) {
            final byTime = a.$2.dateTime.compareTo(b.$2.dateTime);
            return byTime == 0 ? a.$1.compareTo(b.$1) : byTime;
          });
        return List.unmodifiable(indexed.map((item) => item.$2));
      }
    }
    return entries;
  }

  PunchPhase get phase {
    final ordered = chronologicalEntries;
    if (ordered.isEmpty) return PunchPhase.needClockIn;
    switch (ordered.last.type) {
      case TimeEntryType.clockIn:
        return PunchPhase.needBreakStart;
      case TimeEntryType.breakEnd:
        return PunchPhase.needClockOut;
      case TimeEntryType.breakStart:
        return PunchPhase.needBreakEnd;
      case TimeEntryType.clockOut:
        return PunchPhase.completed;
    }
  }

  WorkDay copyWith({
    DayStatusKind? status,
    List<TimeEntry>? entries,
    String? note,
    Duration? expectedWork,
    Duration? expectedBreak,
    bool? closedMonth,
    OvertimeMark? overtimeMark,
    bool clearNote = false,
  }) {
    return WorkDay(
      id: id,
      date: date,
      status: status ?? this.status,
      entries: entries ?? this.entries,
      note: clearNote ? null : (note ?? this.note),
      expectedWork: expectedWork ?? this.expectedWork,
      expectedBreak: expectedBreak ?? this.expectedBreak,
      closedMonth: closedMonth ?? this.closedMonth,
      overtimeMark: overtimeMark ?? this.overtimeMark,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': dateOnly.toIso8601String(),
    'status': status.name,
    'entries': entries.map((e) => e.toJson()).toList(),
    'note': note,
    'expectedWorkMinutes': expectedWork?.inMinutes,
    'expectedBreakMinutes': expectedBreak?.inMinutes,
    'closedMonth': closedMonth,
    'overtimeMark': overtimeMark?.name,
  };

  factory WorkDay.fromJson(Map<String, dynamic> json) => WorkDay(
    id: json['id'] as String,
    date: DateTime.parse(json['date'] as String),
    status: DayStatusKind.fromName(json['status'] as String? ?? 'normal'),
    entries: (json['entries'] as List<dynamic>? ?? [])
        .map((e) => TimeEntry.fromJson(e as Map<String, dynamic>))
        .toList(),
    note: json['note'] as String?,
    expectedWork: json['expectedWorkMinutes'] == null
        ? null
        : Duration(minutes: json['expectedWorkMinutes'] as int),
    expectedBreak: json['expectedBreakMinutes'] == null
        ? null
        : Duration(minutes: json['expectedBreakMinutes'] as int),
    closedMonth: json['closedMonth'] as bool? ?? false,
    overtimeMark: json['overtimeMark'] == null
        ? null
        : OvertimeMark.values.firstWhere(
            (v) => v.name == json['overtimeMark'],
            orElse: () => OvertimeMark.informative,
          ),
  );
}

class WeekdaySchedule {
  const WeekdaySchedule({
    required this.weekday,
    required this.expectedWork,
    required this.expectedBreak,
    required this.isWorkDay,
  });

  /// DateTime.monday = 1 … sunday = 7
  final int weekday;
  final Duration expectedWork;
  final Duration expectedBreak;
  final bool isWorkDay;

  Map<String, dynamic> toJson() => {
    'weekday': weekday,
    'expectedWorkMinutes': expectedWork.inMinutes,
    'expectedBreakMinutes': expectedBreak.inMinutes,
    'isWorkDay': isWorkDay,
  };

  factory WeekdaySchedule.fromJson(Map<String, dynamic> json) =>
      WeekdaySchedule(
        weekday: json['weekday'] as int,
        expectedWork: Duration(minutes: json['expectedWorkMinutes'] as int),
        expectedBreak: Duration(minutes: json['expectedBreakMinutes'] as int),
        isWorkDay: json['isWorkDay'] as bool? ?? true,
      );
}

class UserSettings {
  const UserSettings({
    this.displayName = '',
    this.schedules = const [],
    this.allowOvernight = false,
    this.initialBank = Duration.zero,
    this.bankStartDate,
    this.themeMode = 'system',
    this.notificationsEnabled = true,
    this.remindClockIn,
    this.remindBreak,
    this.remindReturn,
    this.remindClockOut,
    this.securityEnabled = false,
    this.useBiometrics = false,
    this.onboardingDone = false,
    this.bankGoal,
    this.bankGoalMonth,
    this.flexibleSchedule,
  });

  final String displayName;
  final List<WeekdaySchedule> schedules;
  final bool allowOvernight;
  final Duration initialBank;
  final DateTime? bankStartDate;
  final String themeMode;
  final bool notificationsEnabled;
  final String? remindClockIn;
  final String? remindBreak;
  final String? remindReturn;
  final String? remindClockOut;
  final bool securityEnabled;
  final bool useBiometrics;
  final bool onboardingDone;
  final Duration? bankGoal;
  final String? bankGoalMonth;
  final FlexibleSchedule? flexibleSchedule;

  static List<WeekdaySchedule> defaultSchedules() => [
    for (var d = DateTime.monday; d <= DateTime.thursday; d++)
      WeekdaySchedule(
        weekday: d,
        expectedWork: const Duration(hours: 8, minutes: 48),
        expectedBreak: const Duration(hours: 1),
        isWorkDay: true,
      ),
    const WeekdaySchedule(
      weekday: DateTime.friday,
      expectedWork: Duration(hours: 8),
      expectedBreak: Duration(hours: 1),
      isWorkDay: true,
    ),
    const WeekdaySchedule(
      weekday: DateTime.saturday,
      expectedWork: Duration(hours: 4),
      expectedBreak: Duration.zero,
      isWorkDay: false,
    ),
    const WeekdaySchedule(
      weekday: DateTime.sunday,
      expectedWork: Duration.zero,
      expectedBreak: Duration.zero,
      isWorkDay: false,
    ),
  ];

  WeekdaySchedule scheduleFor(DateTime date) {
    final list = schedules.isEmpty ? defaultSchedules() : schedules;
    return list.firstWhere(
      (s) => s.weekday == date.weekday,
      orElse: () => list.first,
    );
  }

  UserSettings copyWith({
    String? displayName,
    List<WeekdaySchedule>? schedules,
    bool? allowOvernight,
    Duration? initialBank,
    DateTime? bankStartDate,
    String? themeMode,
    bool? notificationsEnabled,
    String? remindClockIn,
    String? remindBreak,
    String? remindReturn,
    String? remindClockOut,
    bool? securityEnabled,
    bool? useBiometrics,
    bool? onboardingDone,
    Duration? bankGoal,
    String? bankGoalMonth,
    bool clearBankGoal = false,
    FlexibleSchedule? flexibleSchedule,
    bool clearFlexibleSchedule = false,
  }) {
    return UserSettings(
      displayName: displayName ?? this.displayName,
      schedules: schedules ?? this.schedules,
      allowOvernight: allowOvernight ?? this.allowOvernight,
      initialBank: initialBank ?? this.initialBank,
      bankStartDate: bankStartDate ?? this.bankStartDate,
      themeMode: themeMode ?? this.themeMode,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      remindClockIn: remindClockIn ?? this.remindClockIn,
      remindBreak: remindBreak ?? this.remindBreak,
      remindReturn: remindReturn ?? this.remindReturn,
      remindClockOut: remindClockOut ?? this.remindClockOut,
      securityEnabled: securityEnabled ?? this.securityEnabled,
      useBiometrics: useBiometrics ?? this.useBiometrics,
      onboardingDone: onboardingDone ?? this.onboardingDone,
      bankGoal: clearBankGoal ? null : (bankGoal ?? this.bankGoal),
      bankGoalMonth: clearBankGoal
          ? null
          : (bankGoalMonth ?? this.bankGoalMonth),
      flexibleSchedule: clearFlexibleSchedule
          ? null
          : (flexibleSchedule ?? this.flexibleSchedule),
    );
  }

  Map<String, dynamic> toJson() => {
    'displayName': displayName,
    'schedules': schedules.map((s) => s.toJson()).toList(),
    'allowOvernight': allowOvernight,
    'initialBankMinutes': initialBank.inMinutes,
    'bankStartDate': bankStartDate?.toIso8601String(),
    'themeMode': themeMode,
    'notificationsEnabled': notificationsEnabled,
    'remindClockIn': remindClockIn,
    'remindBreak': remindBreak,
    'remindReturn': remindReturn,
    'remindClockOut': remindClockOut,
    'securityEnabled': securityEnabled,
    'useBiometrics': useBiometrics,
    'onboardingDone': onboardingDone,
    'bankGoalMinutes': bankGoal?.inMinutes,
    'bankGoalMonth': bankGoalMonth,
    'flexibleSchedule': flexibleSchedule?.toJson(),
  };

  factory UserSettings.fromJson(Map<String, dynamic> json) => UserSettings(
    displayName: json['displayName'] as String? ?? '',
    schedules: (json['schedules'] as List<dynamic>? ?? [])
        .map((e) => WeekdaySchedule.fromJson(e as Map<String, dynamic>))
        .toList(),
    allowOvernight: json['allowOvernight'] as bool? ?? false,
    initialBank: Duration(minutes: json['initialBankMinutes'] as int? ?? 0),
    bankStartDate: json['bankStartDate'] == null
        ? null
        : DateTime.parse(json['bankStartDate'] as String),
    themeMode: json['themeMode'] as String? ?? 'system',
    notificationsEnabled: json['notificationsEnabled'] as bool? ?? true,
    remindClockIn: json['remindClockIn'] as String?,
    remindBreak: json['remindBreak'] as String?,
    remindReturn: json['remindReturn'] as String?,
    remindClockOut: json['remindClockOut'] as String?,
    securityEnabled: json['securityEnabled'] as bool? ?? false,
    useBiometrics: json['useBiometrics'] as bool? ?? false,
    onboardingDone: json['onboardingDone'] as bool? ?? false,
    bankGoal: json['bankGoalMinutes'] == null
        ? null
        : Duration(minutes: json['bankGoalMinutes'] as int),
    bankGoalMonth: json['bankGoalMonth'] as String?,
    flexibleSchedule: json['flexibleSchedule'] == null
        ? null
        : FlexibleSchedule.fromJson(
            json['flexibleSchedule'] as Map<String, dynamic>,
          ),
  );
}

class Holiday {
  const Holiday({
    required this.id,
    required this.date,
    required this.name,
    this.recurringYearly = false,
  });

  final String id;
  final DateTime date;
  final String name;
  final bool recurringYearly;

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': DateTime(date.year, date.month, date.day).toIso8601String(),
    'name': name,
    'recurringYearly': recurringYearly,
  };

  factory Holiday.fromJson(Map<String, dynamic> json) => Holiday(
    id: json['id'] as String,
    date: DateTime.parse(json['date'] as String),
    name: json['name'] as String? ?? 'Feriado',
    recurringYearly: json['recurringYearly'] as bool? ?? false,
  );
}

class AuditLog {
  const AuditLog({
    required this.id,
    required this.action,
    required this.createdAt,
    this.detail,
  });

  final String id;
  final String action;
  final DateTime createdAt;
  final String? detail;

  Map<String, dynamic> toJson() => {
    'id': id,
    'action': action,
    'createdAt': createdAt.toIso8601String(),
    'detail': detail,
  };

  factory AuditLog.fromJson(Map<String, dynamic> json) => AuditLog(
    id: json['id'] as String,
    action: json['action'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
    detail: json['detail'] as String?,
  );
}

class ClosedMonth {
  const ClosedMonth({
    required this.yearMonth,
    required this.closedAt,
    required this.summary,
  });

  final String yearMonth;
  final DateTime closedAt;
  final Map<String, dynamic> summary;

  Map<String, dynamic> toJson() => {
    'yearMonth': yearMonth,
    'closedAt': closedAt.toIso8601String(),
    'summary': summary,
  };

  factory ClosedMonth.fromJson(Map<String, dynamic> json) => ClosedMonth(
    yearMonth: json['yearMonth'] as String,
    closedAt: DateTime.parse(json['closedAt'] as String),
    summary: Map<String, dynamic>.from(json['summary'] as Map? ?? {}),
  );
}

class EntryEditHistory {
  const EntryEditHistory({
    required this.id,
    required this.entryId,
    required this.field,
    required this.oldValue,
    required this.newValue,
    required this.changedAt,
  });

  final String id;
  final String entryId;
  final String field;
  final String oldValue;
  final String newValue;
  final DateTime changedAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'entryId': entryId,
    'field': field,
    'oldValue': oldValue,
    'newValue': newValue,
    'changedAt': changedAt.toIso8601String(),
  };

  factory EntryEditHistory.fromJson(Map<String, dynamic> json) =>
      EntryEditHistory(
        id: json['id'] as String,
        entryId: json['entryId'] as String,
        field: json['field'] as String,
        oldValue: json['oldValue'] as String,
        newValue: json['newValue'] as String,
        changedAt: DateTime.parse(json['changedAt'] as String),
      );
}

class DailyBalance {
  const DailyBalance({
    required this.worked,
    required this.breakDuration,
    required this.expected,
    required this.balance,
    required this.incomplete,
    this.expectedExit,
    this.hasExpectation = true,
  });

  final Duration worked;
  final Duration breakDuration;
  final Duration expected;
  final Duration balance;
  final bool incomplete;
  final DateTime? expectedExit;

  /// False when the day is unplanned and no expected duration is known.
  final bool hasExpectation;
}

class MonthlySummary {
  const MonthlySummary({
    required this.year,
    required this.month,
    required this.workedDays,
    required this.completeDays,
    required this.incompleteDays,
    required this.expectedTotal,
    required this.workedTotal,
    required this.overtime,
    required this.negative,
    required this.monthBank,
    required this.accumulatedBank,
    required this.avgDaily,
    required this.maxWorked,
    required this.minWorked,
    required this.absences,
    required this.dayOffs,
    required this.holidays,
    required this.medicalLeaves,
  });

  final int year;
  final int month;
  final int workedDays;
  final int completeDays;
  final int incompleteDays;
  final Duration expectedTotal;
  final Duration workedTotal;
  final Duration overtime;
  final Duration negative;
  final Duration monthBank;
  final Duration accumulatedBank;
  final Duration avgDaily;
  final Duration maxWorked;
  final Duration minWorked;
  final int absences;
  final int dayOffs;
  final int holidays;
  final int medicalLeaves;
}
