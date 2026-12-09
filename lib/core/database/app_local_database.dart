import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../domain/enums.dart';
import '../domain/models.dart';

/// Versioned local store (SQLite/Drift-ready schema as JSON collections).
/// Works offline on device and on the FlutterGo web preview.
class AppLocalDatabase {
  AppLocalDatabase(this._prefs) : _data = _loadData(_prefs);

  Map<String, String> _data;
  Future<void> _pendingWrite = Future<void>.value();
  String? _cachedDaysJson;
  List<WorkDay> _days = const [];
  Map<DateTime, WorkDay> _daysByDate = const {};
  Map<String, WorkDay> _daysById = const {};
  final _encodedDay = Expando<String>();

  final SharedPreferences _prefs;
  static const _schemaVersion = 1;
  static const _kSnapshot = 'mp_local_data_v1';
  static const _kVersion = 'mp_schema_version';
  static const _kDays = 'mp_work_days';
  static const _kSettings = 'mp_settings';
  static const _kHolidays = 'mp_holidays';
  static const _kAudit = 'mp_audit';
  static const _kClosed = 'mp_closed_months';
  static const _kEdits = 'mp_entry_edits';
  static const _uuid = Uuid();
  static const _legacyKeys = [
    _kDays,
    _kSettings,
    _kHolidays,
    _kAudit,
    _kClosed,
    _kEdits,
  ];

  static Map<String, String> _loadData(SharedPreferences prefs) {
    final snapshot = prefs.getString(_kSnapshot);
    if (snapshot != null) {
      return Map<String, String>.from(jsonDecode(snapshot) as Map);
    }
    return {
      for (final key in _legacyKeys)
        if (prefs.getString(key) case final String value) key: value,
    };
  }

  Future<T> _write<T>(
    T Function(Map<String, String>) update, {
    void Function()? onCommitted,
  }) {
    // Read and update a copy after the preceding write has settled.
    final result = _pendingWrite.then((_) async {
      final next = Map<String, String>.of(_data);
      final value = update(next);
      try {
        if (!await _prefs.setString(_kSnapshot, jsonEncode(next))) {
          throw StateError('Não foi possível salvar os dados locais.');
        }
      } catch (_) {
        // SharedPreferences updates its cache before it writes to the device.
        await _prefs.reload();
        rethrow;
      }
      _data = next;
      onCommitted?.call();
      return value;
    });
    _pendingWrite = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return result;
  }

  static Future<AppLocalDatabase> open() async {
    final prefs = await SharedPreferences.getInstance();
    final db = AppLocalDatabase(prefs);
    await db._migrate();
    return db;
  }

  Future<void> _migrate() async {
    final current = _prefs.getInt(_kVersion) ?? 0;
    if (current < 1) {
      if (!_data.containsKey(_kSettings)) {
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
    final raw = _data[key];
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded.cast<Map<String, dynamic>>();
  }

  // ── Settings ──────────────────────────────────────────────────────────

  UserSettings readSettings() {
    final raw = _data[_kSettings];
    if (raw == null) {
      return UserSettings(schedules: UserSettings.defaultSchedules());
    }
    return UserSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> saveSettings(UserSettings settings) => _write((next) {
    next[_kSettings] = jsonEncode(settings.toJson());
  });

  // ── Work days ─────────────────────────────────────────────────────────

  List<WorkDay> readAllDays() {
    final raw = _data[_kDays];
    if (raw != _cachedDaysJson) {
      final days = _readList(_kDays).map(WorkDay.fromJson).toList()
        ..sort((a, b) => a.date.compareTo(b.date));
      _cacheDays(days, raw);
    }
    return _days;
  }

  void _cacheDays(List<WorkDay> days, String? raw) {
    _days = List.unmodifiable(days);
    _daysByDate = {};
    _daysById = {};
    for (final day in _days) {
      _daysByDate.putIfAbsent(day.dateOnly, () => day);
      _daysById.putIfAbsent(day.id, () => day);
    }
    _cachedDaysJson = raw;
  }

  WorkDay? dayByDate(DateTime date) {
    readAllDays();
    return _daysByDate[DateTime(date.year, date.month, date.day)];
  }

  WorkDay? dayById(String id) {
    readAllDays();
    return _daysById[id];
  }

  Future<T> _writeDays<T>(
    T Function(List<WorkDay>, Map<String, String>) update,
  ) {
    late List<WorkDay> days;
    late String encoded;
    return _write((next) {
      days = readAllDays().toList();
      final result = update(days, next);
      days.sort((a, b) => a.date.compareTo(b.date));
      // Reuse the serialized representation of dates unchanged by this write.
      final rows = days.map(
        (day) => _encodedDay[day] ??= jsonEncode(day.toJson()),
      );
      encoded = '[${rows.join(',')}]';
      next[_kDays] = encoded;
      return result;
    }, onCommitted: () => _cacheDays(days, encoded));
  }

  WorkDay _newDay(DateTime date) =>
      WorkDay(id: _uuid.v4(), date: date, status: DayStatusKind.normal);

  Future<WorkDay> upsertDay(
    WorkDay day, {
    String? auditAction,
    String? auditDetail,
  }) => _writeDays((days, next) {
    final idx = days.indexWhere(
      (d) => d.id == day.id || d.dateOnly == day.dateOnly,
    );
    if (idx >= 0) {
      days[idx] = day;
    } else {
      days.add(day);
    }
    if (auditAction != null) {
      next[_kAudit] = _encodeAudit([
        _auditEntry(auditAction, detail: auditDetail),
        ...readAudit(),
      ]);
    }
    return day;
  });

  Future<WorkDay> ensureDay(DateTime date) {
    final existing = dayByDate(date);
    if (existing != null) return Future.value(existing);
    final dateOnly = DateTime(date.year, date.month, date.day);
    return _writeDays((days, _) {
      final existing = dayByDate(dateOnly);
      if (existing != null) return existing;
      final day = _newDay(dateOnly);
      days.add(day);
      return day;
    });
  }

  Future<void> deleteDay(String id) => _writeDays((days, _) {
    days.removeWhere((day) => day.id == id);
  });

  Future<void> markVacationRange(
    DateTime start,
    DateTime end, {
    required String auditDetail,
  }) => _writeDays((days, next) {
    final indices = <DateTime, int>{};
    for (var i = 0; i < days.length; i++) {
      indices.putIfAbsent(days[i].dateOnly, () => i);
    }
    final last = DateTime(end.year, end.month, end.day);
    for (
      var date = DateTime(start.year, start.month, start.day);
      !date.isAfter(last);
      date = DateTime(date.year, date.month, date.day + 1)
    ) {
      final index = indices[date];
      if (index == null) {
        days.add(_newDay(date).copyWith(status: DayStatusKind.vacation));
      } else {
        days[index] = days[index].copyWith(status: DayStatusKind.vacation);
      }
    }
    next[_kAudit] = _encodeAudit([
      _auditEntry('vacation_range', detail: auditDetail),
      ...readAudit(),
    ]);
  });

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

  Future<void> saveHolidays(List<Holiday> items) => _write((next) {
    next[_kHolidays] = jsonEncode(items.map((item) => item.toJson()).toList());
  });

  Future<void> addHoliday(Holiday holiday) => _write((next) {
    final list = [...readHolidays(), holiday];
    next[_kHolidays] = jsonEncode(list.map((item) => item.toJson()).toList());
  });

  List<AuditLog> readAudit() {
    final list = _readList(_kAudit).map(AuditLog.fromJson).toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  AuditLog _auditEntry(String action, {String? detail}) => AuditLog(
    id: _uuid.v4(),
    action: action,
    createdAt: DateTime.now(),
    detail: detail,
  );

  String _encodeAudit(List<AuditLog> entries) =>
      jsonEncode(entries.take(500).map((entry) => entry.toJson()).toList());

  Future<void> addAudit(String action, {String? detail}) => _write((next) {
    next[_kAudit] = _encodeAudit([
      _auditEntry(action, detail: detail),
      ...readAudit(),
    ]);
  });

  List<ClosedMonth> readClosedMonths() =>
      _readList(_kClosed).map(ClosedMonth.fromJson).toList();

  Future<void> closeMonth(ClosedMonth month) => _write((next) {
    final list = readClosedMonths()
      ..removeWhere((item) => item.yearMonth == month.yearMonth)
      ..add(month);
    next[_kClosed] = jsonEncode(list.map((item) => item.toJson()).toList());
  });

  Future<void> reopenMonth(String yearMonth) => _write((next) {
    final list = readClosedMonths().where(
      (item) => item.yearMonth != yearMonth,
    );
    next[_kClosed] = jsonEncode(list.map((item) => item.toJson()).toList());
  });

  bool isMonthClosed(int year, int month) {
    final key = '$year-${month.toString().padLeft(2, '0')}';
    return readClosedMonths().any((m) => m.yearMonth == key);
  }

  List<EntryEditHistory> readEdits() =>
      _readList(_kEdits).map(EntryEditHistory.fromJson).toList();

  Future<void> addEdit(EntryEditHistory edit) => _write((next) {
    final list = [...readEdits(), edit];
    next[_kEdits] = jsonEncode(list.map((item) => item.toJson()).toList());
  });

  // ── Backup ────────────────────────────────────────────────────────────

  Map<String, dynamic> exportBackup() => {
    'schemaVersion': _schemaVersion,
    'exportedAt': DateTime.now().toIso8601String(),
    'settings': readSettings()
        .copyWith(securityEnabled: false, useBiometrics: false)
        .toJson(),
    'workDays': readAllDays().map((e) => e.toJson()).toList(),
    'holidays': readHolidays().map((e) => e.toJson()).toList(),
    'audit': readAudit().map((e) => e.toJson()).toList(),
    'closedMonths': readClosedMonths().map((e) => e.toJson()).toList(),
    'entryEdits': readEdits().map((e) => e.toJson()).toList(),
  };

  Future<BackupPreview> previewBackup(Map<String, dynamic> data) async {
    final backup = _decodeBackup(data);
    final months = <(int, int)>{};
    DateTime? last;
    for (final day in backup.days) {
      months.add((day.date.year, day.date.month));
      for (final entry in day.entries) {
        if (last == null || entry.dateTime.isAfter(last)) last = entry.dateTime;
      }
    }
    return BackupPreview(
      months: months.length,
      records: backup.days.length,
      lastRecord: last,
    );
  }

  Future<void> restoreBackup(Map<String, dynamic> data) async {
    final backup = _decodeBackup(data);
    await _write((next) {
      final local = readSettings();
      next
        ..clear()
        ..addAll(backup.data)
        ..[_kSettings] = jsonEncode(
          backup.settings
              .copyWith(
                securityEnabled: local.securityEnabled,
                useBiometrics: local.useBiometrics,
              )
              .toJson(),
        );
      final history = backup.audit.toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      next[_kAudit] = _encodeAudit([
        _auditEntry('backup_restored'),
        ...history,
      ]);
    });
  }

  ({
    List<WorkDay> days,
    List<AuditLog> audit,
    Map<String, String> data,
    UserSettings settings,
  })
  _decodeBackup(Map<String, dynamic> data) {
    final version = data['schemaVersion'];
    if (data.containsKey('schemaVersion') && version != _schemaVersion) {
      throw const FormatException('Versão de backup incompatível.');
    }
    if (data['settings'] is! Map<String, dynamic> ||
        data['workDays'] is! List) {
      throw const FormatException(
        'O backup precisa conter configurações e jornadas.',
      );
    }

    List<T> decodeList<T>(
      String key,
      T Function(Map<String, dynamic>) fromJson,
    ) {
      if (!data.containsKey(key)) return [];
      return (data[key] as List)
          .map((item) => fromJson(item as Map<String, dynamic>))
          .toList();
    }

    try {
      final settings = UserSettings.fromJson(
        data['settings'] as Map<String, dynamic>,
      );
      final days = decodeList('workDays', WorkDay.fromJson);
      final holidays = decodeList('holidays', Holiday.fromJson);
      final audit = decodeList('audit', AuditLog.fromJson);
      final closed = decodeList('closedMonths', ClosedMonth.fromJson);
      final edits = decodeList('entryEdits', EntryEditHistory.fromJson);
      return (
        days: days,
        audit: audit,
        settings: settings,
        data: {
          _kDays: jsonEncode(days.map((item) => item.toJson()).toList()),
          _kHolidays: jsonEncode(
            holidays.map((item) => item.toJson()).toList(),
          ),
          _kClosed: jsonEncode(closed.map((item) => item.toJson()).toList()),
          _kEdits: jsonEncode(edits.map((item) => item.toJson()).toList()),
        },
      );
    } on TypeError {
      throw const FormatException('O backup contém dados inválidos.');
    } on ArgumentError {
      throw const FormatException('O backup contém dados inválidos.');
    }
  }

  Future<void> wipeAll() async {
    await _write((next) {
      final settings = UserSettings(schedules: UserSettings.defaultSchedules());
      next
        ..clear()
        ..[_kSettings] = jsonEncode(settings.toJson())
        ..[_kAudit] = _encodeAudit([_auditEntry('data_wiped')]);
    });
    for (final key in _legacyKeys) {
      await _prefs.remove(key);
    }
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
