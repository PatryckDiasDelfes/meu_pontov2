import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../domain/enums.dart';
import '../domain/models.dart';

/// Versioned local store (SQLite/Drift-ready schema as JSON collections).
/// Works offline on device and on the FlutterGo web preview.
class AppLocalDatabase {
  AppLocalDatabase(this._prefs);

  final SharedPreferences _prefs;
  static const _schemaVersion = 1;
  static const _kVersion = 'mp_schema_version';
  static const _kDays = 'mp_work_days';
  static const _kSettings = 'mp_settings';
  static const _kHolidays = 'mp_holidays';
  static const _kAudit = 'mp_audit';
  static const _kClosed = 'mp_closed_months';
  static const _kEdits = 'mp_entry_edits';
  static const _uuid = Uuid();

  static Future<AppLocalDatabase> open() async {
    final prefs = await SharedPreferences.getInstance();
    final db = AppLocalDatabase(prefs);
    await db._migrate();
    return db;
  }

  Future<void> _migrate() async {
    final current = _prefs.getInt(_kVersion) ?? 0;
    if (current < 1) {
      if (!_prefs.containsKey(_kSettings)) {
        await saveSettings(
          UserSettings(
            schedules: UserSettings.defaultSchedules(),
            remindClockIn: '08:00',
            remindBreak: '12:00',
            remindReturn: '13:00',
            remindClockOut: '18:00',
          ),
        );
      }
      await _prefs.setInt(_kVersion, _schemaVersion);
    }
  }

  List<Map<String, dynamic>> _readList(String key) {
    final raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded.cast<Map<String, dynamic>>();
  }

  Future<void> _writeList(String key, List<Map<String, dynamic>> items) async {
    await _prefs.setString(key, jsonEncode(items));
  }

  // ── Settings ──────────────────────────────────────────────────────────

  UserSettings readSettings() {
    final raw = _prefs.getString(_kSettings);
    if (raw == null) {
      return UserSettings(schedules: UserSettings.defaultSchedules());
    }
    return UserSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> saveSettings(UserSettings settings) async {
    await _prefs.setString(_kSettings, jsonEncode(settings.toJson()));
  }

  // ── Work days ─────────────────────────────────────────────────────────

  List<WorkDay> readAllDays() {
    return _readList(_kDays).map(WorkDay.fromJson).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
  }

  WorkDay? dayByDate(DateTime date) {
    final key = DateTime(date.year, date.month, date.day);
    for (final d in readAllDays()) {
      if (d.dateOnly == key) return d;
    }
    return null;
  }

  Future<WorkDay> upsertDay(WorkDay day) async {
    final list = readAllDays();
    final idx = list.indexWhere(
      (d) => d.id == day.id || d.dateOnly == day.dateOnly,
    );
    if (idx >= 0) {
      list[idx] = day;
    } else {
      list.add(day);
    }
    await _writeList(_kDays, list.map((e) => e.toJson()).toList());
    return day;
  }

  Future<WorkDay> ensureDay(DateTime date) async {
    final existing = dayByDate(date);
    if (existing != null) return existing;
    final day = WorkDay(
      id: _uuid.v4(),
      date: DateTime(date.year, date.month, date.day),
      status: DayStatusKind.normal,
    );
    return upsertDay(day);
  }

  Future<void> deleteDay(String id) async {
    final list = readAllDays().where((d) => d.id != id).toList();
    await _writeList(_kDays, list.map((e) => e.toJson()).toList());
  }

  List<WorkDay> daysInMonth(int year, int month) {
    return readAllDays()
        .where((d) => d.date.year == year && d.date.month == month)
        .toList();
  }

  List<WorkDay> daysInRange(DateTime start, DateTime end) {
    final s = DateTime(start.year, start.month, start.day);
    final e = DateTime(end.year, end.month, end.day);
    return readAllDays()
        .where((d) => !d.dateOnly.isBefore(s) && !d.dateOnly.isAfter(e))
        .toList();
  }

  // ── Holidays ──────────────────────────────────────────────────────────

  List<Holiday> readHolidays() =>
      _readList(_kHolidays).map(Holiday.fromJson).toList();

  Future<void> saveHolidays(List<Holiday> items) async {
    await _writeList(_kHolidays, items.map((e) => e.toJson()).toList());
  }

  Future<void> addHoliday(Holiday holiday) async {
    final list = readHolidays()..add(holiday);
    await saveHolidays(list);
  }

  // ── Audit ─────────────────────────────────────────────────────────────

  List<AuditLog> readAudit() {
    final list = _readList(_kAudit).map(AuditLog.fromJson).toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  Future<void> addAudit(String action, {String? detail}) async {
    final list = readAudit();
    list.insert(
      0,
      AuditLog(
        id: _uuid.v4(),
        action: action,
        createdAt: DateTime.now(),
        detail: detail,
      ),
    );
    await _writeList(_kAudit, list.take(500).map((e) => e.toJson()).toList());
  }

  // ── Closed months ─────────────────────────────────────────────────────

  List<ClosedMonth> readClosedMonths() =>
      _readList(_kClosed).map(ClosedMonth.fromJson).toList();

  Future<void> closeMonth(ClosedMonth month) async {
    final list = readClosedMonths()
      ..removeWhere((m) => m.yearMonth == month.yearMonth)
      ..add(month);
    await _writeList(_kClosed, list.map((e) => e.toJson()).toList());
  }

  Future<void> reopenMonth(String yearMonth) async {
    final list = readClosedMonths()
        .where((m) => m.yearMonth != yearMonth)
        .toList();
    await _writeList(_kClosed, list.map((e) => e.toJson()).toList());
  }

  bool isMonthClosed(int year, int month) {
    final key = '$year-${month.toString().padLeft(2, '0')}';
    return readClosedMonths().any((m) => m.yearMonth == key);
  }

  // ── Edit history ──────────────────────────────────────────────────────

  List<EntryEditHistory> readEdits() =>
      _readList(_kEdits).map(EntryEditHistory.fromJson).toList();

  Future<void> addEdit(EntryEditHistory edit) async {
    final list = readEdits()..add(edit);
    await _writeList(_kEdits, list.map((e) => e.toJson()).toList());
  }

  // ── Backup ────────────────────────────────────────────────────────────

  Map<String, dynamic> exportBackup() => {
    'schemaVersion': _schemaVersion,
    'exportedAt': DateTime.now().toIso8601String(),
    'settings': readSettings().toJson(),
    'workDays': readAllDays().map((e) => e.toJson()).toList(),
    'holidays': readHolidays().map((e) => e.toJson()).toList(),
    'audit': readAudit().map((e) => e.toJson()).toList(),
    'closedMonths': readClosedMonths().map((e) => e.toJson()).toList(),
    'entryEdits': readEdits().map((e) => e.toJson()).toList(),
  };

  Future<BackupPreview> previewBackup(Map<String, dynamic> data) async {
    final days = (data['workDays'] as List<dynamic>? ?? []).length;
    final months = <String>{};
    for (final raw in (data['workDays'] as List<dynamic>? ?? [])) {
      final d = DateTime.parse((raw as Map)['date'] as String);
      months.add('${d.year}-${d.month}');
    }
    DateTime? last;
    for (final raw in (data['workDays'] as List<dynamic>? ?? [])) {
      final day = WorkDay.fromJson(raw as Map<String, dynamic>);
      for (final e in day.entries) {
        if (last == null || e.dateTime.isAfter(last)) last = e.dateTime;
      }
    }
    return BackupPreview(
      months: months.length,
      records: days,
      lastRecord: last,
    );
  }

  Future<void> restoreBackup(Map<String, dynamic> data) async {
    final settings = UserSettings.fromJson(
      data['settings'] as Map<String, dynamic>? ?? {},
    );
    await saveSettings(settings);
    final days = (data['workDays'] as List<dynamic>? ?? [])
        .map((e) => WorkDay.fromJson(e as Map<String, dynamic>))
        .toList();
    await _writeList(_kDays, days.map((e) => e.toJson()).toList());
    final holidays = (data['holidays'] as List<dynamic>? ?? [])
        .map((e) => Holiday.fromJson(e as Map<String, dynamic>))
        .toList();
    await saveHolidays(holidays);
    final audit = (data['audit'] as List<dynamic>? ?? [])
        .map((e) => AuditLog.fromJson(e as Map<String, dynamic>))
        .toList();
    await _writeList(_kAudit, audit.map((e) => e.toJson()).toList());
    final closed = (data['closedMonths'] as List<dynamic>? ?? [])
        .map((e) => ClosedMonth.fromJson(e as Map<String, dynamic>))
        .toList();
    await _writeList(_kClosed, closed.map((e) => e.toJson()).toList());
    final edits = (data['entryEdits'] as List<dynamic>? ?? [])
        .map((e) => EntryEditHistory.fromJson(e as Map<String, dynamic>))
        .toList();
    await _writeList(_kEdits, edits.map((e) => e.toJson()).toList());
    await addAudit('backup_restored');
  }

  Future<void> wipeAll() async {
    await _prefs.remove(_kDays);
    await _prefs.remove(_kHolidays);
    await _prefs.remove(_kAudit);
    await _prefs.remove(_kClosed);
    await _prefs.remove(_kEdits);
    await saveSettings(
      UserSettings(schedules: UserSettings.defaultSchedules()),
    );
    await addAudit('data_wiped');
  }

  static String newId() => _uuid.v4();
}

class BackupPreview {
  const BackupPreview({
    required this.months,
    required this.records,
    this.lastRecord,
  });

  final int months;
  final int records;
  final DateTime? lastRecord;
}
