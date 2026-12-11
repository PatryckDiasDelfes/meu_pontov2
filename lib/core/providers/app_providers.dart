import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../database/app_local_database.dart';
import '../domain/enums.dart';
import '../domain/models.dart';
import '../domain/time_calculation_service.dart';
import '../extensions/duration_format.dart';
import 'sync_hooks.dart';

final databaseProvider = FutureProvider<AppLocalDatabase>((ref) async {
  return AppLocalDatabase.open();
});

final calcProvider = Provider<TimeCalculationService>((ref) {
  return const TimeCalculationService();
});

final settingsProvider =
    StateNotifierProvider<SettingsNotifier, AsyncValue<UserSettings>>((ref) {
      return SettingsNotifier(ref);
    });

class SettingsNotifier extends StateNotifier<AsyncValue<UserSettings>> {
  SettingsNotifier(this._ref) : super(const AsyncValue.loading()) {
    initialLoad = _load();
  }

  late final Future<void> initialLoad;

  final Ref _ref;

  Future<void> _load() async {
    final result = await AsyncValue.guard(() async {
      final db = await _ref.read(databaseProvider.future);
      return db.readSettings();
    });
    if (mounted) state = result;
  }

  Future<void> save(UserSettings settings) async {
    final db = await _ref.read(databaseProvider.future);
    await db.saveSettings(settings);
    state = AsyncValue.data(settings);
    notifyLocalDataChanged();
  }

  Future<void> reload() => _load();
}

final workDaysProvider =
    StateNotifierProvider<WorkDaysNotifier, AsyncValue<List<WorkDay>>>((ref) {
      return WorkDaysNotifier(ref);
    });

class WorkDaysNotifier extends StateNotifier<AsyncValue<List<WorkDay>>> {
  WorkDaysNotifier(this._ref) : super(const AsyncValue.loading()) {
    initialLoad = _load();
  }

  late final Future<void> initialLoad;

  final Ref _ref;
  static const _uuid = Uuid();

  Future<void> _load() async {
    final result = await AsyncValue.guard(() async {
      final db = await _ref.read(databaseProvider.future);
      return db.readAllDays();
    });
    if (mounted &&
        !(state.hasValue &&
            result.hasValue &&
            identical(state.valueOrNull, result.valueOrNull))) {
      state = result;
    }
  }

  Future<void> refresh() => _load();

  Future<WorkDay> ensureToday() async {
    final db = await _ref.read(databaseProvider.future);
    final day = await db.ensureDay(DateTime.now());
    await _load();
    return day;
  }

  Future<WorkDay> ensureDate(DateTime date) async {
    final db = await _ref.read(databaseProvider.future);
    final day = await db.ensureDay(date);
    await _load();
    return day;
  }

  Future<void> _pendingPunch = Future<void>.value();

  Future<({TimeEntry? entry, String? error})> registerPunch({
    required TimeEntryType type,
    DateTime? at,
    EntryOrigin origin = EntryOrigin.automatic,
  }) {
    final timestamp = at ?? DateTime.now();
    final result = _pendingPunch.then(
      (_) => _registerPunch(type, timestamp, origin),
    );
    _pendingPunch = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return result;
  }

  Future<({TimeEntry? entry, String? error})> _registerPunch(
    TimeEntryType type,
    DateTime at,
    EntryOrigin origin,
  ) async {
    final db = await _ref.read(databaseProvider.future);
    final calc = _ref.read(calcProvider);
    final settings = db.readSettings();
    final date = at.dateOnly;
    if (origin == EntryOrigin.automatic &&
        date.isAfter(DateTime.now().dateOnly)) {
      return (
        entry: null,
        error: 'Não é possível registrar ponto em data futura.',
      );
    }

    final existing = origin == EntryOrigin.automatic
        ? punchDayFor(db.dayByDate, at, allowOvernight: settings.allowOvernight)
        : db.dayByDate(date);
    final day =
        existing ??
        WorkDay(id: _uuid.v4(), date: date, status: DayStatusKind.normal);
    if (db.isMonthClosed(day.date.year, day.date.month)) {
      return (
        entry: null,
        error: 'Este mês está fechado. Reabra o mês para editar.',
      );
    }
    final ordered = day.chronologicalEntries;
    if (ordered.isNotEmpty && at.isBefore(ordered.last.dateTime)) {
      return (
        entry: null,
        error: 'O horário é anterior à última batida desta jornada.',
      );
    }

    final entry = TimeEntry(
      id: _uuid.v4(),
      workDayId: day.id,
      type: type,
      dateTime: at,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      origin: origin,
    );
    final updated = day.copyWith(entries: [...day.entries, entry]);
    final error = calc.validateEntries(
      updated,
      allowOvernight: settings.allowOvernight,
    );
    if (error != null) return (entry: null, error: error);

    await db.upsertDay(
      updated,
      auditAction: 'entry_created',
      auditDetail: '${type.labelPt} às ${at.asBrTime}',
    );
    await _load();
    notifyLocalDataChanged();
    return (entry: entry, error: null);
  }

  Future<String?> updateEntryTime({
    required String dayId,
    required TimeEntryType type,
    required DateTime newTime,
  }) async {
    final db = await _ref.read(databaseProvider.future);
    final calc = _ref.read(calcProvider);
    final settings = db.readSettings();
    var day = db.dayById(dayId);
    if (day == null) return 'Dia não encontrado.';
    if (db.isMonthClosed(day.date.year, day.date.month)) {
      return 'Este mês está fechado. Reabra o mês para editar.';
    }
    final existing = day.entryOf(type);
    final old = existing?.dateTime;
    final entry =
        existing?.copyWith(
          dateTime: newTime,
          updatedAt: DateTime.now(),
          origin: EntryOrigin.manual,
          edited: true,
        ) ??
        TimeEntry(
          id: _uuid.v4(),
          workDayId: day.id,
          type: type,
          dateTime: newTime,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
          origin: EntryOrigin.manual,
          edited: true,
        );
    final entries = [...day.entries.where((e) => e.id != existing?.id), entry]
      ..sort((a, b) => a.dateTime.compareTo(b.dateTime));
    day = day.copyWith(entries: entries);
    final error = calc.validateEntries(
      day,
      allowOvernight: settings.allowOvernight,
    );
    if (error != null) return error;
    await db.upsertDay(day);
    if (old != null) {
      await db.addEdit(
        EntryEditHistory(
          id: _uuid.v4(),
          entryId: entry.id,
          field: type.name,
          oldValue: old.toIso8601String(),
          newValue: newTime.toIso8601String(),
          changedAt: DateTime.now(),
        ),
      );
    }
    await db.addAudit('entry_edited', detail: type.labelPt);
    await _load();
    _ref.invalidate(todayProvider);
    notifyLocalDataChanged();
    return null;
  }

  Future<TimeEntry?> undoPunch(TimeEntry entry) {
    final result = _pendingPunch.then((_) async {
      final db = await _ref.read(databaseProvider.future);
      final day = db.dayById(entry.workDayId);
      if (day == null || db.isMonthClosed(day.date.year, day.date.month)) {
        return null;
      }
      final ordered = day.chronologicalEntries;
      if (ordered.lastOrNull?.id != entry.id) return null;
      await db.upsertDay(
        day.copyWith(entries: ordered.sublist(0, ordered.length - 1)),
        auditAction: 'entry_deleted',
        auditDetail: entry.type.labelPt,
      );
      await _load();
      notifyLocalDataChanged();
      return entry;
    });
    _pendingPunch = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return result;
  }

  Future<TimeEntry?> deleteEntry({
    required String dayId,
    required TimeEntryType type,
  }) async {
    final db = await _ref.read(databaseProvider.future);
    final day = db.dayById(dayId);
    if (day == null || db.isMonthClosed(day.date.year, day.date.month)) {
      return null;
    }
    final entry = day.entryOf(type);
    if (entry == null) return null;
    await db.upsertDay(
      day.copyWith(
        entries: day.entries.where((e) => e.id != entry.id).toList(),
      ),
    );
    await db.addAudit('entry_deleted', detail: type.labelPt);
    await _load();
    _ref.invalidate(todayProvider);
    notifyLocalDataChanged();
    return entry;
  }

  Future<void> restoreEntry(WorkDay day, TimeEntry entry) async {
    final db = await _ref.read(databaseProvider.future);
    final current = db.dayByDate(day.date) ?? day;
    if (db.isMonthClosed(current.date.year, current.date.month) ||
        entry.workDayId != current.id ||
        current.entries.any((existing) => existing.id == entry.id)) {
      return;
    }
    final updated = current.copyWith(entries: [...current.entries, entry]);
    final settings = db.readSettings();
    final error = _ref.read(calcProvider).validateEntries(
      updated,
      allowOvernight: settings.allowOvernight,
    );
    if (error != null) return;
    await db.upsertDay(
      updated,
      auditAction: 'entry_restored',
      auditDetail: entry.type.labelPt,
    );
    await _load();
    _ref.invalidate(todayProvider);
    notifyLocalDataChanged();
  }

  Future<void> updateDayMeta({
    required String dayId,
    DayStatusKind? status,
    String? note,
    Duration? expectedWork,
    bool clearNote = false,
  }) async {
    final db = await _ref.read(databaseProvider.future);
    final day = db.dayById(dayId);
    if (day == null || db.isMonthClosed(day.date.year, day.date.month)) {
      return;
    }
    final updated = day.copyWith(
      status: status,
      note: note,
      expectedWork: expectedWork,
      clearNote: clearNote,
    );
    await db.upsertDay(updated);
    await _load();
    _ref.invalidate(todayProvider);
    notifyLocalDataChanged();
  }

  Future<void> markVacationRange(DateTime start, DateTime end) async {
    final db = await _ref.read(databaseProvider.future);
    final first = DateTime(start.year, start.month, start.day);
    final last = DateTime(end.year, end.month, end.day);
    if (last.isBefore(first)) return;
    for (
      var date = first;
      !date.isAfter(last);
      date = DateTime(date.year, date.month, date.day + 1)
    ) {
      if (db.isMonthClosed(date.year, date.month)) return;
    }
    await db.markVacationRange(
      first,
      last,
      auditDetail: '${first.asBrDate}–${last.asBrDate}',
    );
    await _load();
    notifyLocalDataChanged();
  }
}

/// An open shift may continue on the calendar day after its start.
WorkDay? punchDayFor(
  WorkDay? Function(DateTime) dayByDate,
  DateTime at, {
  required bool allowOvernight,
}) {
  final today = dayByDate(at);
  if (!allowOvernight || (today?.entries.isNotEmpty ?? false)) return today;

  final previous = dayByDate(DateTime(at.year, at.month, at.day - 1));
  final clockIn = previous?.entryOf(TimeEntryType.clockIn);
  if (clockIn == null ||
      previous?.phase == PunchPhase.completed ||
      at.isBefore(clockIn.dateTime) ||
      at.difference(clockIn.dateTime) >= const Duration(days: 1)) {
    return today;
  }
  return previous;
}

final todayProvider = Provider<AsyncValue<WorkDay?>>((ref) {
  final days = ref.watch(workDaysProvider);
  final db = ref.watch(databaseProvider).valueOrNull;
  return days.whenData((_) => db?.dayByDate(DateTime.now()));
});

final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>((
  ref,
) {
  return ThemeModeNotifier(ref);
});

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier(this._ref) : super(ThemeMode.system) {
    _sync();
    _ref.listen(settingsProvider, (_, next) {
      next.whenData((s) => state = _fromName(s.themeMode));
    });
  }

  final Ref _ref;

  void _sync() {
    final settings = _ref.read(settingsProvider).valueOrNull;
    if (settings != null) state = _fromName(settings.themeMode);
  }

  ThemeMode _fromName(String name) {
    switch (name) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  Future<void> setMode(ThemeMode mode) async {
    state = mode;
    final current = _ref.read(settingsProvider).valueOrNull;
    if (current == null) return;
    final name = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    await _ref
        .read(settingsProvider.notifier)
        .save(current.copyWith(themeMode: name));
  }
}

final bankTotalProvider = Provider<Duration>((ref) {
  final days = ref.watch(workDaysProvider).valueOrNull ?? [];
  final settings =
      ref.watch(settingsProvider).valueOrNull ??
      UserSettings(schedules: UserSettings.defaultSchedules());
  final calc = ref.watch(calcProvider);
  return calc.accumulateBank(days: days, settings: settings);
});
