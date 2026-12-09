import 'flexible_schedule_models.dart';

/// Resolves planned expectations without converting an unplanned date into
/// either a day off or a zero-hour debit.
class FlexibleScheduleEngine {
  const FlexibleScheduleEngine();

  DaySchedule? scheduleFor(FlexibleSchedule profile, DateTime date) =>
      profile.resolve(date);

  /// null means that no expectation is known for this date.
  int? expectedMinutesFor(FlexibleSchedule profile, DateTime date) {
    final schedule = profile.resolve(date);
    if (schedule == null || schedule.kind == ScheduledDayKind.unplanned) {
      return null;
    }
    return schedule.expectedMinutes;
  }

  /// A later-entered expectation can be compared with the preserved actual
  /// duration. Returns null when the date still has no expectation.
  int? balanceMinutes({
    required FlexibleSchedule profile,
    required DateTime date,
    required int workedMinutes,
  }) {
    final expected = expectedMinutesFor(profile, date);
    if (expected == null) return null;
    return workedMinutes - expected;
  }

  /// Contract totals are period-level references. They are deliberately not
  /// spread over individual dates without an explicit allocation policy.
  int? contractMinutesFor(FlexibleSchedule profile) =>
      profile.contractLoad?.minutes;
}
