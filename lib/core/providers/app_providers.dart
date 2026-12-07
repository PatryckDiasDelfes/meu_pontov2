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
    _load();
  }

  final Ref _ref;

  Future<void> _load() async {
    final db = await _ref.read(databaseProvider.future);
    state = AsyncValue.data(db.readSettings());
  }

  Future<void> save(UserSettings settings) async {
    final db = await _ref.read(databaseProvider.future);
    await db.saveSettings(settings);
    state = AsyncValue.data(settings);
    _ref.invalidate(workDaysProvider);
    _ref.invalidate(todayProvider);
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
    _load();
  }

  final Ref _ref;
  static const _uuid = Uuid();

  Future<void> _load() async {
    final db = await _ref.read(databaseProvider.future);
    state = AsyncValue.data(db.readAllDays());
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

  Future<String?> registerPunch({
    required TimeEntryType type,
    DateTime? at,
    EntryOrigin origin = EntryOrigin.automatic,
  }) async {
    final db = await _ref.read(databaseProvider.future);
    final calc = _ref.read(calcProvider);
    final settings = db.readSettings();
    final now = at ?? DateTime.now();
    final dayDate = DateTime(now.year, now.month, now.day);

    if (origin == EntryOrigin.automatic &&
        dayDate.isAfter(DateTime.now().dateOnly)) {
      return 'Não é possível registrar ponto em data futura.';
    }

    if (db.isMonthClosed(dayDate.year, dayDate.month)) {
      return 'Este mês está fechado. Reabra o mês para editar.';
    }

    var day = await db.ensureDay(dayDate);
    final ordered = day.chronologicalEntries;
    final lastType = ordered.isEmpty ? null : ordered.last.type;
    final canStartAnotherBreak =
        type == TimeEntryType.breakStart &&
        day.phase == PunchPhase.needClockOut &&
        lastType == TimeEntryType.breakEnd;
    if (type == TimeEntryType.clockIn &&
        day.entryOf(TimeEntryType.clockIn) != null) {
      return 'Já existe uma entrada para esta jornada.';
    }
    if (type == TimeEntryType.breakStart &&
        day.phase != PunchPhase.needBreakStart &&
        !canStartAnotherBreak) {
      return 'Finalize o intervalo atual antes de iniciar outro.';
    }
    if (type == TimeEntryType.breakEnd &&
        day.phase != PunchPhase.needBreakEnd) {
      return 'Não há intervalo em andamento para finalizar.';
    }
    if (type == TimeEntryType.clockOut &&
        day.phase != PunchPhase.needClockOut) {
      return 'A jornada ainda não está pronta para a saída.';
    }
    if (type == TimeEntryType.clockOut &&
        day.entryOf(TimeEntryType.clockOut) != null) {
      return 'A jornada já foi finalizada.';
    }

    final entry = TimeEntry(
      id: _uuid.v4(),
      workDayId: day.id,
      type: type,
      dateTime: now,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      origin: origin,
    );
    final updated = day.copyWith(entries: [...day.entries, entry]);
    final error = calc.validateEntries(
      updated,
      allowOvernight: settings.allowOvernight,
    );
    if (error != null) return error;

    await db.upsertDay(updated);
    await db.addAudit(
      'entry_created',
      detail: '${type.labelPt} às ${now.asBrTime}',
    );
    await _load();
    _ref.invalidate(todayProvider);
    notifyLocalDataChanged();
    return null;
  }

  Future<String?> updateEntryTime({
    required String dayId,
    required TimeEntryType type,
    required DateTime newTime,
  }) async {
    final db = await _ref.read(databaseProvider.future);
    final calc = _ref.read(calcProvider);
    final settings = db.readSettings();
    final days = db.readAllDays();
    final idx = days.indexWhere((d) => d.id == dayId);
    if (idx < 0) return 'Dia não encontrado.';
    var day = days[idx];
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

  Future<TimeEntry?> deleteEntryById({
    required String dayId,
    required String entryId,
  }) async {
    final db = await _ref.read(databaseProvider.future);
    final days = db.readAllDays();
    final idx = days.indexWhere((d) => d.id == dayId);
    if (idx < 0) return null;
    final day = days[idx];
    TimeEntry? entry;
    for (final item in day.entries) {
      if (item.id == entryId) { entry = item; break; }
    }
    if (entry == null) return null;
    await db.upsertDay(day.copyWith(
      entries: day.entries.where((e) => e.id != entryId).toList(),
    ));
    await db.addAudit('entry_deleted', detail: entry.type.labelPt);
    await _load();
    _ref.invalidate(todayProvider);
    notifyLocalDataChanged();
    return entry;
  }

  Future<TimeEntry?> deleteEntry({
    required String dayId,
    required TimeEntryType type,
  }) async {
    final db = await _ref.read(databaseProvider.future);
    final days = db.readAllDays();
    final idx = days.indexWhere((d) => d.id == dayId);
    if (idx < 0) return null;
    final day = days[idx];
    final entry = day.entryOf(type);
    if (entry == null) return null;
    await db.upsertDay(
      day.copyWith(entries: day.entries.where((e) => e.id != entry.id).toList()),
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
    await db.upsertDay(current.copyWith(entries: [...current.entries, entry]));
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
    final days = db.readAllDays();
    final idx = days.indexWhere((d) => d.id == dayId);
    if (idx < 0) return;
    final updated = days[idx].copyWith(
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
    var cursor = DateTime(start.year, start.month, start.day);
    final last = DateTime(end.year, end.month, end.day);
    while (!cursor.isAfter(last)) {
      final day = await db.ensureDay(cursor);
      await db.upsertDay(day.copyWith(status: DayStatusKind.vacation));
      cursor = cursor.add(const Duration(days: 1));
    }
    await db.addAudit(
      'vacation_range',
      detail: '${start.asBrDate}–${end.asBrDate}',
    );
    await _load();
    notifyLocalDataChanged();
  }
}

final todayProvider = Provider<AsyncValue<WorkDay?>>((ref) {
  final days = ref.watch(workDaysProvider);
  return days.whenData((list) {
    final now = DateTime.now();
    final key = DateTime(now.year, now.month, now.day);
    for (final d in list) {
      if (d.dateOnly == key) return d;
    }
    return null;
  });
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
