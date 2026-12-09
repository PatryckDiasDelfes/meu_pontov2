enum TimeEntryType {
  clockIn,
  breakStart,
  breakEnd,
  clockOut;

  String get labelPt {
    switch (this) {
      case TimeEntryType.clockIn:
        return 'Entrada';
      case TimeEntryType.breakStart:
        return 'Saída para intervalo';
      case TimeEntryType.breakEnd:
        return 'Retorno do intervalo';
      case TimeEntryType.clockOut:
        return 'Saída';
    }
  }

  String get shortLabelPt {
    switch (this) {
      case TimeEntryType.clockIn:
        return 'Entrada';
      case TimeEntryType.breakStart:
        return 'Intervalo';
      case TimeEntryType.breakEnd:
        return 'Retorno';
      case TimeEntryType.clockOut:
        return 'Saída';
    }
  }

  TimeEntryType? get next {
    switch (this) {
      case TimeEntryType.clockIn:
        return TimeEntryType.breakStart;
      case TimeEntryType.breakStart:
        return TimeEntryType.breakEnd;
      case TimeEntryType.breakEnd:
        return TimeEntryType.clockOut;
      case TimeEntryType.clockOut:
        return null;
    }
  }

  static TimeEntryType? fromName(String name) {
    for (final v in TimeEntryType.values) {
      if (v.name == name) return v;
    }
    return null;
  }
}

enum DayStatusKind {
  normal,
  dayOff,
  holiday,
  vacation,
  medicalLeave,
  absence,
  compensation,
  timeBank,
  externalWork,
  training,
  other;

  String get labelPt {
    switch (this) {
      case DayStatusKind.normal:
        return 'Dia normal';
      case DayStatusKind.dayOff:
        return 'Folga';
      case DayStatusKind.holiday:
        return 'Feriado';
      case DayStatusKind.vacation:
        return 'Férias';
      case DayStatusKind.medicalLeave:
        return 'Atestado';
      case DayStatusKind.absence:
        return 'Falta';
      case DayStatusKind.compensation:
        return 'Compensação';
      case DayStatusKind.timeBank:
        return 'Banco de horas';
      case DayStatusKind.externalWork:
        return 'Trabalho externo';
      case DayStatusKind.training:
        return 'Treinamento';
      case DayStatusKind.other:
        return 'Outro';
    }
  }

  bool get countsAsWorked =>
      this == DayStatusKind.normal ||
      this == DayStatusKind.compensation ||
      this == DayStatusKind.timeBank ||
      this == DayStatusKind.externalWork ||
      this == DayStatusKind.training;

  bool get isExempt =>
      this == DayStatusKind.dayOff ||
      this == DayStatusKind.holiday ||
      this == DayStatusKind.vacation ||
      this == DayStatusKind.medicalLeave;

  static DayStatusKind fromName(String name) {
    for (final v in DayStatusKind.values) {
      if (v.name == name) return v;
    }
    return DayStatusKind.normal;
  }
}

enum EntryOrigin { automatic, manual }

enum PunchPhase {
  needClockIn,
  needBreakStart,
  needBreakEnd,
  needClockOut,
  completed;

  String get buttonLabel {
    switch (this) {
      case PunchPhase.needClockIn:
        return 'Registrar entrada';
      case PunchPhase.needBreakStart:
        return 'Sair para intervalo';
      case PunchPhase.needBreakEnd:
        return 'Retornar do intervalo';
      case PunchPhase.needClockOut:
        return 'Registrar saída';
      case PunchPhase.completed:
        return 'Jornada concluída';
    }
  }

  TimeEntryType? get entryType {
    switch (this) {
      case PunchPhase.needClockIn:
        return TimeEntryType.clockIn;
      case PunchPhase.needBreakStart:
        return TimeEntryType.breakStart;
      case PunchPhase.needBreakEnd:
        return TimeEntryType.breakEnd;
      case PunchPhase.needClockOut:
        return TimeEntryType.clockOut;
      case PunchPhase.completed:
        return null;
    }
  }
}

enum OvertimeMark { authorized, compensated, paid, informative }
