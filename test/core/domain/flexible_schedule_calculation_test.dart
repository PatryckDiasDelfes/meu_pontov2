import 'package:flutter_test/flutter_test.dart';
import 'package:quero_que_voc_desenvolva/core/domain/enums.dart';
import 'package:quero_que_voc_desenvolva/core/domain/flexible_schedule_models.dart';
import 'package:quero_que_voc_desenvolva/core/domain/models.dart';
import 'package:quero_que_voc_desenvolva/core/domain/time_calculation_service.dart';

void main() {
  const calculator = TimeCalculationService();

  WorkDay completedDay(DateTime date) {
    final start = DateTime(date.year, date.month, date.day, 8);
    final end = start.add(const Duration(hours: 7));
    return WorkDay(
      id: 'day-${date.day}',
      date: date,
      status: DayStatusKind.normal,
      entries: [
        TimeEntry(
          id: 'in', workDayId: 'day-${date.day}',
          type: TimeEntryType.clockIn, dateTime: start,
          createdAt: start, updatedAt: start,
        ),
        TimeEntry(
          id: 'out', workDayId: 'day-${date.day}',
          type: TimeEntryType.clockOut, dateTime: end,
          createdAt: end, updatedAt: end,
        ),
      ],
    );
  }


  test('date-specific expectation overrides legacy day expectation', () {
    final date = DateTime(2026, 12, 3);
    final day = completedDay(date).copyWith(
      expectedWork: const Duration(hours: 8),
    );
    final settings = UserSettings(
      flexibleSchedule: FlexibleSchedule(mode: ScheduleMode.onDemand).withDate(
        date,
        const DaySchedule(
          kind: ScheduledDayKind.work,
          expectedWorkMinutes: 400,
        ),
      ),
    );

    final balance = calculator.dailyBalance(day, settings);
    expect(balance.hasExpectation, isTrue);
    expect(balance.expected, const Duration(minutes: 400));
    expect(balance.balance, const Duration(minutes: 20));
  });

  test('explicit unplanned date suppresses a legacy day expectation', () {
    final date = DateTime(2026, 12, 3);
    final day = completedDay(date).copyWith(
      expectedWork: const Duration(hours: 8),
    );
    final settings = UserSettings(
      flexibleSchedule: FlexibleSchedule(mode: ScheduleMode.onDemand).withDate(
        date,
        const DaySchedule(kind: ScheduledDayKind.unplanned),
      ),
    );

    final balance = calculator.dailyBalance(day, settings);
    expect(balance.hasExpectation, isFalse);
    expect(balance.balance, Duration.zero);
  });

  test('derives planned breaks and exit from multiple work periods', () {
    final date = DateTime(2026, 12, 3); // Thursday
    final settings = UserSettings(
      flexibleSchedule: FlexibleSchedule(
        mode: ScheduleMode.planned,
        weekdayRules: {
          DateTime.thursday: const DaySchedule(
            kind: ScheduledDayKind.work,
            periods: [
              WorkPeriod(startMinute: 8 * 60, endMinute: 12 * 60),
              WorkPeriod(startMinute: 13 * 60, endMinute: 15 * 60),
              WorkPeriod(startMinute: 15 * 60 + 15, endMinute: 17 * 60),
            ],
          ),
        },
      ),
    );
    final completed = completedDay(date);
    final day = completed.copyWith(
      entries: completed.entries
          .where((entry) => entry.type != TimeEntryType.clockOut)
          .toList(),
    );

    expect(
      calculator.expectedBreakFor(day, settings),
      const Duration(minutes: 75),
    );
    expect(
      calculator.expectedExit(day, settings),
      DateTime(2026, 12, 3, 17),
    );
  });

  test('unplanned day records worked time without bank credit or debit', () {
    final date = DateTime(2026, 12, 3);
    final day = completedDay(date);
    final settings = UserSettings(
      flexibleSchedule: FlexibleSchedule(mode: ScheduleMode.onDemand),
    );

    final balance = calculator.dailyBalance(day, settings);
    expect(balance.worked, const Duration(hours: 7));
    expect(balance.hasExpectation, isFalse);
    expect(balance.balance, Duration.zero);
    expect(calculator.accumulateBank(days: [day], settings: settings), Duration.zero);
  });

  test('later date expectation enables a traceable daily difference', () {
    final date = DateTime(2026, 12, 3);
    final day = completedDay(date);
    final settings = UserSettings(
      flexibleSchedule: FlexibleSchedule(mode: ScheduleMode.onDemand).withDate(
        date,
        const DaySchedule(
          kind: ScheduledDayKind.work,
          expectedWorkMinutes: 400,
        ),
      ),
    );

    final balance = calculator.dailyBalance(day, settings);
    expect(balance.hasExpectation, isTrue);
    expect(balance.balance, const Duration(minutes: 20));
    expect(calculator.accumulateBank(days: [day], settings: settings),
        const Duration(minutes: 20));
  });

  test('expectativa de trabalho respeita a escala flexível no fechamento', () {
    final date = DateTime(2026, 12, 10);
    final planned = UserSettings(
      flexibleSchedule: FlexibleSchedule(
        mode: ScheduleMode.planned,
        weekdayRules: {
          date.weekday: const DaySchedule(
            kind: ScheduledDayKind.work,
            expectedWorkMinutes: 480,
          ),
        },
      ),
    );
    final onDemand = UserSettings(
      flexibleSchedule: FlexibleSchedule(mode: ScheduleMode.onDemand),
    );
    final dayOff = UserSettings(
      flexibleSchedule: FlexibleSchedule(
        mode: ScheduleMode.planned,
        weekdayRules: {
          date.weekday: const DaySchedule(kind: ScheduledDayKind.dayOff),
        },
      ),
    );

    expect(calculator.hasExpectedWork(null, date, planned), isTrue);
    expect(calculator.hasExpectedWork(null, date, onDemand), isFalse);
    expect(calculator.hasExpectedWork(null, date, dayOff), isFalse);
    final explicitDay = WorkDay(
      id: 'explicit',
      date: date,
      status: DayStatusKind.normal,
      expectedWork: const Duration(hours: 6),
    );
    expect(
      calculator.hasExpectedWork(explicitDay, date, onDemand),
      isTrue,
    );

    final dateOff = onDemand.copyWith(
      flexibleSchedule: onDemand.flexibleSchedule!.withDate(
        date,
        const DaySchedule(kind: ScheduledDayKind.dayOff),
      ),
    );
    expect(
      calculator.hasExpectedWork(explicitDay, date, dateOff),
      isFalse,
    );
  });
}
