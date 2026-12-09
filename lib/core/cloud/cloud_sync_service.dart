import '../database/app_local_database.dart';
import '../domain/models.dart';
import 'firebase_bootstrap.dart';

enum CloudSyncStatus {
  idle,
  offlineLocal,
  needsConfig,
  signedOut,
  syncing,
  synced,
  error,
}

class CloudSyncSnapshot {
  const CloudSyncSnapshot({
    required this.status,
    this.message,
    this.email,
    this.lastSyncedAt,
  });

  final CloudSyncStatus status;
  final String? message;
  final String? email;
  final DateTime? lastSyncedAt;

  CloudSyncSnapshot copyWith({
    CloudSyncStatus? status,
    String? message,
    String? email,
    DateTime? lastSyncedAt,
    bool clearMessage = false,
  }) {
    return CloudSyncSnapshot(
      status: status ?? this.status,
      message: clearMessage ? null : (message ?? this.message),
      email: email ?? this.email,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    );
  }
}

/// Offline-first mirror helpers. Firestore client attaches after App setup.
class CloudSyncService {
  CloudSyncService(this._db);

  final AppLocalDatabase _db;

  DateTime? lastSyncedAt;
  String? lastError;

  bool get canSync => FirebaseBootstrap.ready;

  Future<void> pushAll() async {
    if (!canSync) return;
  }

  Future<void> pushDay(WorkDay day) async {
    if (!canSync) return;
  }

  Future<void> pushSettings(UserSettings settings) async {
    if (!canSync) return;
  }

  Future<void> pullAndMerge() async {
    if (!canSync) return;
  }

  /// Merge records by stable entry ID, retaining multiple breaks in one shift.
  WorkDay mergeDay(WorkDay local, WorkDay cloud) {
    final byId = <String, TimeEntry>{};
    for (final entry in [...cloud.entries, ...local.entries]) {
      final previous = byId[entry.id];
      if (previous == null || entry.updatedAt.isAfter(previous.updatedAt)) {
        byId[entry.id] = entry;
      }
    }
    final entries = byId.values.toList()
      ..sort((a, b) {
        final byDate = a.dateTime.compareTo(b.dateTime);
        return byDate != 0 ? byDate : a.id.compareTo(b.id);
      });
    final note = (local.note?.isNotEmpty ?? false) ? local.note : cloud.note;
    return local.copyWith(
      entries: entries,
      status: local.status,
      note: note,
      expectedWork: local.expectedWork ?? cloud.expectedWork,
    );
  }

  String dayKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Map<String, dynamic> localBundle() => {
    'settings': _db.readSettings().toJson(),
    'workDays': _db.readAllDays().map((e) => e.toJson()).toList(),
    'holidays': _db.readHolidays().map((e) => e.toJson()).toList(),
    'closedMonths': _db.readClosedMonths().map((e) => e.toJson()).toList(),
    'entryEdits': _db.readEdits().map((e) => e.toJson()).toList(),
  };
}
