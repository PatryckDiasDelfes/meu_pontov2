import 'enums.dart';
import 'flexible_schedule_models.dart';
import 'models.dart';

/// Single source of truth for worked time, break, balance and expected exit.
class TimeCalculationService {
  const TimeCalculationService();

  /// Whether a date has a known, positive work expectation.
  ///
  /// Explicit expectations stored on a work day take precedence. When a
  /// flexible schedule is configured, legacy weekday rules are not consulted:
  /// an on-demand or unplanned date must not be reported as a missing punch.
  bool hasExpectedWork(WorkDay? day, DateTime date, UserSettings settings) {
    if (day?.status.isExempt == true) return false;

    final flexible = settings.flexibleSchedule;
    final dateOverride = flexible?.dateOverrideFor(date);
    if (dateOverride != null) {
      return dateOverride.kind == ScheduledDayKind.work &&
          (dateOverride.expectedMinutes ?? 0) > 0;
    }

    final explicit = day?.expectedWork;
    if (explicit != null) return explicit > Duration.zero;

    if (flexible == null) {
      final legacy = settings.scheduleFor(date);
      return legacy.isWorkDay && legacy.expectedWork > Duration.zero;
    }

    final scheduled = flexible.resolve(date);
    return scheduled?.kind == ScheduledDayKind.work &&
        (scheduled?.expectedMinutes ?? 0) > 0;
  }

  Duration expectedFor(WorkDay day, UserSettings settings) {
    final flexible = settings.flexibleSchedule;
    final explicit = flexible?.dateOverrideFor(day.date);
    if (explicit != null) {
      return Duration(minutes: explicit.expectedMinutes ?? 0);
    }
    if (day.expectedWork != null) return day.expectedWork!;
    if (day.status.isExempt) return Duration.zero;
    if (flexible != null) {
      final resolved = flexible.resolve(day.date);
      if (resolved == null || resolved.kind == ScheduledDayKind.unplanned) {
        return Duration.zero;
      }
      return Duration(minutes: resolved.expectedMinutes ?? 0);
    }
    final schedule = settings.scheduleFor(day.date);
    if (!schedule.isWorkDay) return Duration.zero;
    return schedule.expectedWork;
  }

  Duration expectedBreakFor(WorkDay day, UserSettings settings) {
    if (day.expectedBreak != null) return day.expectedBreak!;
    final flexible = settings.flexibleSchedule;
    if (flexible != null) {
      final schedule = flexible.resolve(day.date);
      if (schedule == null || schedule.periods.length < 2) {
        return Duration.zero;
      }
      final periods = [...schedule.periods]
        ..sort((a, b) => a.startMinute.compareTo(b.startMinute));
      var totalGap = 0;
      for (var i = 1; i < periods.length; i++) {
        final previous = periods[i - 1];
        final previousEnd = previous.endMinute + previous.endDayOffset * 1440;
        final nextStart = periods[i].startMinute;
        if (nextStart > previousEnd) totalGap += nextStart - previousEnd;
      }
      return Duration(minutes: totalGap);
    }
    return settings.scheduleFor(day.date).expectedBreak;
  }

  /// Sum recorded work segments and the elapsed portion of an active shift.
  Duration workedDuration(
    WorkDay day, {
    required bool allowOvernight,
    DateTime? now,
  }) {
    DateTime? start;
    var total = Duration.zero;
    for (final entry in day.chronologicalEntries) {
      switch (entry.type) {
        case TimeEntryType.clockIn:
        case TimeEntryType.breakEnd:
          start = entry.dateTime;
        case TimeEntryType.breakStart:
        case TimeEntryType.clockOut:
          if (start != null) total += entry.dateTime.difference(start);
          start = null;
      }
    }
    if (start != null) {
      total += _liveDuration(day, start, now ?? DateTime.now(), allowOvernight);
    }
    return total;
  }

  /// Sum recorded breaks and the elapsed portion of an active break.
  Duration breakDuration(
    WorkDay day, {
    required bool allowOvernight,
    DateTime? now,
  }) {
    var total = Duration.zero;
    DateTime? start;
    for (final entry in day.chronologicalEntries) {
      if (entry.type == TimeEntryType.breakStart) {
        start = entry.dateTime;
      } else if (entry.type == TimeEntryType.breakEnd && start != null) {
        total += entry.dateTime.difference(start);
        start = null;
      }
    }
    if (start != null) {
      total += _liveDuration(day, start, now ?? DateTime.now(), allowOvernight);
    }
    return total;
  }

  Duration _liveDuration(
    WorkDay day,
    DateTime start,
    DateTime now,
    bool allowOvernight,
  ) {
    final elapsed = now.difference(start);
    if (elapsed.isNegative) return Duration.zero;
    final today = DateTime(now.year, now.month, now.day);
    if (day.dateOnly == today) return elapsed;
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    final clockIn = day.entryOf(TimeEntryType.clockIn);
    if (allowOvernight &&
        day.dateOnly == yesterday &&
        clockIn != null &&
        now.difference(clockIn.dateTime) < const Duration(days: 1)) {
      return elapsed;
    }
    return Duration.zero;
  }

  bool isIncomplete(WorkDay day) {
    if (!day.status.countsAsWorked) return false;
    final phase = day.phase;
    if (phase == PunchPhase.completed) return false;
    if (phase == PunchPhase.needClockIn) {
      // Past work day with no punch → incomplete if expected work > 0
      final today = DateTime.now();
      final d = day.dateOnly;
      final isPast = d.isBefore(DateTime(today.year, today.month, today.day));
      return isPast;
    }
    return true;
  }

  DateTime? expectedExit(WorkDay day, UserSettings settings) {
    final clockIn = day.entryOf(TimeEntryType.clockIn)?.dateTime;
    if (clockIn == null) return null;
    if (day.entryOf(TimeEntryType.clockOut) != null) return null;
    final expected = expectedFor(day, settings);
    if (expected == Duration.zero) return null;
    final scheduled = settings.flexibleSchedule?.resolve(day.date);
    if (scheduled != null && scheduled.periods.isNotEmpty) {
      final lastPeriod = scheduled.periods.reduce((a, b) {
        final aEnd = a.endMinute + a.endDayOffset * 1440;
        final bEnd = b.endMinute + b.endDayOffset * 1440;
        return aEnd >= bEnd ? a : b;
      });
      return DateTime(day.date.year, day.date.month, day.date.day).add(
        Duration(
          minutes: lastPeriod.endMinute + lastPeriod.endDayOffset * 1440,
        ),
      );
    }
    final expectedBreak = expectedBreakFor(day, settings);
    final recordedBreak = breakDuration(
      day,
      allowOvernight: settings.allowOvernight,
    );
    final breakTaken =
        day.phase == PunchPhase.needBreakEnd || recordedBreak == Duration.zero
        ? expectedBreak
        : recordedBreak;
    return clockIn.add(expected).add(breakTaken);
  }

  DailyBalance dailyBalance(WorkDay day, UserSettings settings) {
    final worked = workedDuration(day, allowOvernight: settings.allowOvernight);
    final br = breakDuration(day, allowOvernight: settings.allowOvernight);
    final expected = expectedFor(day, settings);
    final hasExpectation = _hasExpectation(day, settings);
    Duration balance = Duration.zero;
    if (day.status.isExempt) {
      balance = Duration.zero;
    } else if (hasExpectation &&
        (day.phase == PunchPhase.completed ||
            day.entryOf(TimeEntryType.clockIn) != null)) {
      balance = worked - expected;
    }
    return DailyBalance(
      worked: worked,
      breakDuration: br,
      expected: expected,
      balance: balance,
      incomplete: isIncomplete(day),
      expectedExit: expectedExit(day, settings),
      hasExpectation: hasExpectation,
    );
  }

  bool _hasExpectation(WorkDay day, UserSettings settings) {
    final flexible = settings.flexibleSchedule;
    final explicit = flexible?.dateOverrideFor(day.date);
    final resolved = explicit ?? flexible?.resolve(day.date);
    return explicit != null
        ? explicit.kind != ScheduledDayKind.unplanned &&
              (explicit.kind != ScheduledDayKind.work ||
                  explicit.expectedMinutes != null)
        : day.expectedWork != null ||
              flexible == null ||
              (resolved != null &&
                  resolved.kind != ScheduledDayKind.unplanned &&
                  (resolved.kind != ScheduledDayKind.work ||
                      resolved.expectedMinutes != null));
  }

  /// Simulate leaving at [exitAt].
  DailyBalance simulateExit(
    WorkDay day,
    UserSettings settings,
    DateTime exitAt,
  ) {
    final fake = day.copyWith(
      entries: [
        ...day.entries.where((e) => e.type != TimeEntryType.clockOut),
        TimeEntry(
          id: 'sim',
          workDayId: day.id,
          type: TimeEntryType.clockOut,
          dateTime: exitAt,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
          origin: EntryOrigin.manual,
        ),
      ],
    );
    return dailyBalance(fake, settings);
  }

  Duration accumulateBank({
    required List<WorkDay> days,
    required UserSettings settings,
    DateTime? until,
  }) {
    var total = settings.initialBank;
    final start = settings.bankStartDate;
    for (final day in days) {
      if (start != null && day.dateOnly.isBefore(start)) continue;
      if (until != null && day.dateOnly.isAfter(until)) continue;
      if (day.status == DayStatusKind.absence) {
        if (day.expectedWork != null ||
            settings.flexibleSchedule == null ||
            settings.flexibleSchedule!.resolve(day.date)?.kind ==
                ScheduledDayKind.work) {
          total -= expectedFor(day, settings);
        }
        continue;
      }
      if (!day.status.isExempt &&
          day.phase == PunchPhase.completed &&
          _hasExpectation(day, settings)) {
        total +=
            workedDuration(day, allowOvernight: settings.allowOvernight) -
            expectedFor(day, settings);
      }
    }
    return total;
  }

  String? validateEntries(WorkDay day, {required bool allowOvernight}) {
    final ordered = day.chronologicalEntries;
    var entered = false;
    var onBreak = false;
    var finished = false;
    DateTime? firstIn;
    DateTime? previous;
    for (final entry in ordered) {
      final at = entry.dateTime;
      if (previous != null && at.isBefore(previous)) {
        return 'Os registros precisam estar em ordem cronológica.';
      }
      if (!allowOvernight &&
          firstIn != null &&
          DateTime(at.year, at.month, at.day) !=
              DateTime(firstIn.year, firstIn.month, firstIn.day)) {
        return 'A jornada atravessa a meia-noite, mas essa opção está desativada.';
      }
      switch (entry.type) {
        case TimeEntryType.clockIn:
          if (entered) return 'Já existe uma entrada nesta jornada.';
          entered = true;
          firstIn = at;
          break;
        case TimeEntryType.breakStart:
          if (!entered) return 'Não é possível ter intervalo sem entrada.';
          if (onBreak) return 'Já existe um intervalo em andamento.';
          if (finished) return 'Não é possível iniciar intervalo após a saída.';
          onBreak = true;
          break;
        case TimeEntryType.breakEnd:
          if (!onBreak) return 'Retorno sem saída para intervalo.';
          onBreak = false;
          break;
        case TimeEntryType.clockOut:
          if (!entered) return 'Saída sem entrada.';
          if (onBreak) return 'Finalize o intervalo antes da saída.';
          if (finished) return 'Já existe uma saída nesta jornada.';
          finished = true;
          break;
      }
      previous = at;
    }
    return null;
  }

  Duration compensationSuggestion({
    required Duration bank,
    required int remainingWorkDays,
  }) {
    if (!bank.isNegative || remainingWorkDays <= 0) return Duration.zero;
    final perDay = (-bank.inMinutes / remainingWorkDays).ceil();
    return Duration(minutes: perDay);
  }
}
