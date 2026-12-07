import 'package:flutter_test/flutter_test.dart';
import 'package:quero_que_voc_desenvolva/core/domain/enums.dart';
import 'package:quero_que_voc_desenvolva/core/domain/models.dart';
import 'package:quero_que_voc_desenvolva/core/domain/time_calculation_service.dart';

void main() {
  const calc = TimeCalculationService();
  final settings = UserSettings(schedules: UserSettings.defaultSchedules());

  TimeEntry entry(TimeEntryType type, DateTime at) => TimeEntry(
    id: type.name,
    workDayId: 'd1',
    type: type,
    dateTime: at,
    createdAt: at,
    updatedAt: at,
  );

  test('worked time excludes break', () {
    final day = WorkDay(
      id: 'd1',
      date: DateTime(2026, 11, 10),
      status: DayStatusKind.normal,
      entries: [
        entry(TimeEntryType.clockIn, DateTime(2026, 11, 10, 8, 2)),
        entry(TimeEntryType.breakStart, DateTime(2026, 11, 10, 12, 1)),
        entry(TimeEntryType.breakEnd, DateTime(2026, 11, 10, 13, 3)),
        entry(TimeEntryType.clockOut, DateTime(2026, 11, 10, 18, 12)),
      ],
    );
    final bal = calc.dailyBalance(day, settings);
    expect(bal.worked, const Duration(hours: 9, minutes: 8));
    expect(bal.breakDuration, const Duration(hours: 1, minutes: 2));
  });

  test('punch phase allows the first break after clock-in', () {
    final day = WorkDay(
      id: 'd1',
      date: DateTime(2026, 11, 10),
      status: DayStatusKind.normal,
      entries: [entry(TimeEntryType.clockIn, DateTime(2026, 11, 10, 8))],
    );
    expect(day.phase, PunchPhase.needBreakStart);
  });

  test('multiple breaks are paired and accumulated chronologically', () {
    final day = WorkDay(
      id: 'd1',
      date: DateTime(2026, 11, 10),
      status: DayStatusKind.normal,
      entries: [
        entry(TimeEntryType.clockIn, DateTime(2026, 11, 10, 8)),
        entry(TimeEntryType.breakStart, DateTime(2026, 11, 10, 10)),
        entry(TimeEntryType.breakEnd, DateTime(2026, 11, 10, 10, 15)),
        entry(TimeEntryType.breakStart, DateTime(2026, 11, 10, 12)),
        entry(TimeEntryType.breakEnd, DateTime(2026, 11, 10, 12, 30)),
        entry(TimeEntryType.breakStart, DateTime(2026, 11, 10, 15)),
        entry(TimeEntryType.breakEnd, DateTime(2026, 11, 10, 15, 10)),
        entry(TimeEntryType.clockOut, DateTime(2026, 11, 10, 17)),
      ],
    );
    expect(
      calc.workedDuration(day, allowOvernight: false),
      const Duration(hours: 8, minutes: 5),
    );
    expect(
      calc.breakDuration(day, allowOvernight: false),
      const Duration(minutes: 55),
    );
    expect(day.entriesOf(TimeEntryType.breakStart), hasLength(3));
    expect(day.phase, PunchPhase.completed);
    expect(calc.validateEntries(day, allowOvernight: false), isNull);

    final restored = WorkDay.fromJson(day.toJson());
    expect(restored.entriesOf(TimeEntryType.breakEnd), hasLength(3));
    expect(
      calc.workedDuration(restored, allowOvernight: false),
      const Duration(hours: 8, minutes: 5),
    );
  });

  test('overnight shift', () {
    final day = WorkDay(
      id: 'd1',
      date: DateTime(2026, 11, 10),
      status: DayStatusKind.normal,
      entries: [
        entry(TimeEntryType.clockIn, DateTime(2026, 11, 10, 22)),
        entry(TimeEntryType.clockOut, DateTime(2026, 11, 11, 6)),
      ],
    );
    final overnight = settings.copyWith(allowOvernight: true);
    final worked = calc.workedDuration(day, allowOvernight: true);
    expect(worked, const Duration(hours: 8));
    expect(calc.validateEntries(day, allowOvernight: false), isNotNull);
    expect(calc.validateEntries(day, allowOvernight: true), isNull);
    expect(calc.dailyBalance(day, overnight).worked, const Duration(hours: 8));
  });

  test('expected exit', () {
    final day = WorkDay(
      id: 'd1',
      date: DateTime(2026, 11, 10),
      status: DayStatusKind.normal,
      entries: [
        entry(TimeEntryType.clockIn, DateTime(2026, 11, 10, 8, 2)),
        entry(TimeEntryType.breakStart, DateTime(2026, 11, 10, 12, 1)),
        entry(TimeEntryType.breakEnd, DateTime(2026, 11, 10, 13, 3)),
      ],
    );
    final exit = calc.expectedExit(day, settings);
    expect(exit, isNotNull);
    expect(exit!.hour, greaterThanOrEqualTo(17));
  });

  test('incomplete detection', () {
    final day = WorkDay(
      id: 'd1',
      date: DateTime(2026, 11, 9),
      status: DayStatusKind.normal,
      entries: [
        entry(TimeEntryType.clockIn, DateTime(2026, 11, 9, 8)),
        entry(TimeEntryType.breakStart, DateTime(2026, 11, 9, 12)),
      ],
    );
    expect(calc.isIncomplete(day), isTrue);
  });

  test('jornada antiga incompleta conserva apenas as horas registradas', () {
    final day = WorkDay(
      id: 'd1',
      date: DateTime(2026, 11, 9),
      status: DayStatusKind.normal,
      entries: [
        entry(TimeEntryType.clockIn, DateTime(2026, 11, 9, 22)),
        entry(TimeEntryType.breakStart, DateTime(2026, 11, 10, 0)),
        entry(TimeEntryType.breakEnd, DateTime(2026, 11, 10, 1)),
      ],
    );
    expect(
      calc.workedDuration(
        day,
        allowOvernight: true,
        now: DateTime(2026, 11, 10, 2),
      ),
      const Duration(hours: 3),
    );
    expect(
      calc.workedDuration(
        day,
        allowOvernight: true,
        now: DateTime(2026, 11, 11),
      ),
      const Duration(hours: 2),
    );
  });
}
