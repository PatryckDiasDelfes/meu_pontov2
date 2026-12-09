extension DurationFormatX on Duration {
  /// Formats as `1h32`, `-42 min`, `+12 min`, `0 min`.
  String get asHoursMinutes {
    final negative = isNegative;
    final absolute = abs();
    final totalMinutes = absolute.inMinutes;
    final hours = totalMinutes ~/ 60;
    final minutes = totalMinutes % 60;
    final sign = negative ? '-' : '';
    if (hours == 0) return '$sign$minutes min';
    if (minutes == 0) return '$sign${hours}h';
    final mm = minutes.toString().padLeft(2, '0');
    return '$sign${hours}h$mm';
  }

  /// Signed bank-style: `+1h32` / `-42 min`.
  String get asSignedHoursMinutes {
    if (inMinutes == 0) return '0 min';
    if (!isNegative) return '+$asHoursMinutes';
    return asHoursMinutes;
  }
}

extension DateTimeFormatBr on DateTime {
  String get asBrDate {
    final d = day.toString().padLeft(2, '0');
    final m = month.toString().padLeft(2, '0');
    return '$d/$m/$year';
  }

  String get asBrTime {
    final h = hour.toString().padLeft(2, '0');
    final m = minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  /// Clock display with seconds; punch history keeps the compact HH:mm format.
  String get asBrClockTime {
    final h = hour.toString().padLeft(2, '0');
    final m = minute.toString().padLeft(2, '0');
    final s = second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  String get asBrDateTime => '$asBrDate às $asBrTime';

  DateTime get dateOnly => DateTime(year, month, day);

  bool isSameDay(DateTime other) =>
      year == other.year && month == other.month && day == other.day;
}
