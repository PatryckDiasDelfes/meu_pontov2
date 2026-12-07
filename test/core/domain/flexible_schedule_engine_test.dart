import 'package:flutter_test/flutter_test.dart';
import 'package:quero_que_voc_desenvolva/core/domain/flexible_schedule_engine.dart';
import 'package:quero_que_voc_desenvolva/core/domain/flexible_schedule_models.dart';
import 'package:quero_que_voc_desenvolva/core/domain/models.dart';

void main() {
  const engine = FlexibleScheduleEngine();

  group('FlexibleScheduleEngine', () {
    test('does not create a balance when a date has no expectation', () {
      final profile = FlexibleSchedule(mode: ScheduleMode.onDemand);
      expect(
        engine.balanceMinutes(
          profile: profile,
          date: DateTime(2026, 12, 3),
          workedMinutes: 420,
        ),
        isNull,
      );
    });

    test('allows expectation to be entered later for a single date', () {
      final date = DateTime(2026, 12, 3);
      final profile = FlexibleSchedule(mode: ScheduleMode.onDemand).withDate(
        date,
        const DaySchedule(
          kind: ScheduledDayKind.work,
          expectedWorkMinutes: 400,
        ),
      );
      expect(
        engine.balanceMinutes(
          profile: profile,
          date: date,
          workedMinutes: 420,
        ),
        20,
      );
      expect(engine.expectedMinutesFor(profile, date.add(const Duration(days: 1))), isNull);
    });

    test('date override has priority over weekday rule and cycle', () {
      final date = DateTime(2026, 12, 3); // Thursday
      final profile = FlexibleSchedule(
        mode: ScheduleMode.hybrid,
        weekdayRules: {
          DateTime.thursday: const DaySchedule(
            kind: ScheduledDayKind.work,
            expectedWorkMinutes: 480,
          ),
        },
        cycle: ScheduleCycle(
          anchorDate: date,
          pattern: const [
            DaySchedule(kind: ScheduledDayKind.dayOff),
            DaySchedule(kind: ScheduledDayKind.work, expectedWorkMinutes: 360),
          ],
        ),
      ).withDate(date, const DaySchedule(kind: ScheduledDayKind.dayOff));

      expect(engine.expectedMinutesFor(profile, date), 0);
      expect(engine.expectedMinutesFor(profile, date.add(const Duration(days: 1))), 360);
    });

    test('sums multiple work periods and supports overnight periods', () {
      const day = DaySchedule(
        kind: ScheduledDayKind.work,
        periods: [
          WorkPeriod(startMinute: 8 * 60, endMinute: 12 * 60),
          WorkPeriod(startMinute: 13 * 60, endMinute: 17 * 60),
          WorkPeriod(
            startMinute: 22 * 60,
            endMinute: 6 * 60,
            endDayOffset: 1,
          ),
        ],
      );
      expect(day.expectedMinutes, 16 * 60);
    });


    test('generates approved schedule presets including 12x36', () {
      final anchor = DateTime(2026, 12, 3);
      final twelveByThirtySix = ScheduleCycle.fromPreset(
        anchorDate: anchor,
        preset: SchedulePreset.twelveByThirtySix,
      );
      expect(twelveByThirtySix.cycleDays, 2);
      expect(
        twelveByThirtySix.scheduleFor(anchor).expectedMinutes,
        12 * 60,
      );
      expect(
        twelveByThirtySix.scheduleFor(anchor.add(const Duration(days: 1))).kind,
        ScheduledDayKind.dayOff,
      );

      expect(
        twelveByThirtySix.scheduleFor(anchor.add(const Duration(days: 2))).expectedMinutes,
        12 * 60,
      );

      final fiveByTwo = ScheduleCycle.fromPreset(
        anchorDate: anchor,
        preset: SchedulePreset.fiveByTwo,
      );
      final sixByOne = ScheduleCycle.fromPreset(
        anchorDate: anchor,
        preset: SchedulePreset.sixByOne,
      );
      expect(fiveByTwo.cycleDays, 7);
      expect(
        fiveByTwo.scheduleFor(anchor.add(const Duration(days: 5))).kind,
        ScheduledDayKind.dayOff,
      );
      expect(sixByOne.cycleDays, 7);
      expect(
        sixByOne.scheduleFor(anchor.add(const Duration(days: 6))).kind,
        ScheduledDayKind.dayOff,
      );

      final fourByThree = ScheduleCycle.fromPreset(
        anchorDate: anchor,
        preset: SchedulePreset.fourByThree,
        workMinutes: 7 * 60 + 20,
      );
      expect(fourByThree.cycleDays, 7);
      expect(fourByThree.scheduleFor(anchor).expectedMinutes, 440);
      expect(
        fourByThree.scheduleFor(anchor.add(const Duration(days: 4))).kind,
        ScheduledDayKind.dayOff,
      );
    });

    test('round-trips flexible schedule JSON', () {
      final original = FlexibleSchedule(
        mode: ScheduleMode.hybrid,
        weekdayRules: {
          DateTime.monday: const DaySchedule(
            kind: ScheduledDayKind.work,
            periods: [WorkPeriod(startMinute: 540, endMinute: 1020)],
          ),
        },
        contractLoad: const ContractLoad(
          kind: ContractLoadKind.weekly,
          minutes: 2640,
        ),
        dateOverrides: [
          DateSchedule(
            date: DateTime(2026, 12, 3),
            schedule: const DaySchedule(kind: ScheduledDayKind.dayOff),
          ),
        ],
      );
      final restored = FlexibleSchedule.fromJson(original.toJson());
      expect(restored.mode, ScheduleMode.hybrid);
      expect(restored.contractLoad?.minutes, 2640);
      expect(
        restored.resolve(DateTime(2026, 12, 3))?.kind,
        ScheduledDayKind.dayOff,
      );
    });

    test('UserSettings persists the flexible profile', () {
      final original = UserSettings(
        flexibleSchedule: FlexibleSchedule(
          mode: ScheduleMode.onDemand,
          contractLoad: const ContractLoad(
            kind: ContractLoadKind.monthly,
            minutes: 9600,
          ),
        ),
      );
      final restored = UserSettings.fromJson(original.toJson());
      expect(restored.flexibleSchedule?.mode, ScheduleMode.onDemand);
      expect(restored.flexibleSchedule?.contractLoad?.minutes, 9600);
    });

    test('legacy settings without flexible profile remain readable', () {
      final restored = UserSettings.fromJson({
        'displayName': 'Pessoa',
        'schedules': [],
        'initialBankMinutes': 0,
      });
      expect(restored.flexibleSchedule, isNull);
      expect(restored.displayName, 'Pessoa');
    });
  });
}
