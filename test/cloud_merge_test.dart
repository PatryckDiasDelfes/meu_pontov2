import 'package:flutter_test/flutter_test.dart';
import 'package:quero_que_voc_desenvolva/core/cloud/cloud_sync_service.dart';
import 'package:quero_que_voc_desenvolva/core/database/app_local_database.dart';
import 'package:quero_que_voc_desenvolva/core/domain/enums.dart';
import 'package:quero_que_voc_desenvolva/core/domain/models.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  TimeEntry entry({
    required String id,
    required TimeEntryType type,
    required DateTime at,
    DateTime? updatedAt,
  }) => TimeEntry(
    id: id,
    workDayId: 'd1',
    type: type,
    dateTime: at,
    createdAt: at,
    updatedAt: updatedAt ?? at,
    origin: EntryOrigin.automatic,
  );

  WorkDay day(List<TimeEntry> entries) => WorkDay(
    id: 'd1',
    date: DateTime(2026, 11, 10),
    status: DayStatusKind.normal,
    entries: entries,
  );

  test('mergeDay keeps the newest version of the same stable entry ID', () async {
    final db = await AppLocalDatabase.open();
    final sync = CloudSyncService(db);
    final local = day([
      entry(
        id: 'clock-in',
        type: TimeEntryType.clockIn,
        at: DateTime(2026, 11, 10, 8),
      ),
    ]);
    final cloud = day([
      entry(
        id: 'clock-in',
        type: TimeEntryType.clockIn,
        at: DateTime(2026, 11, 10, 8, 5),
        updatedAt: DateTime(2026, 11, 10, 9),
      ),
    ]);

    final merged = sync.mergeDay(local, cloud);

    expect(merged.entries, hasLength(1));
    expect(merged.entries.single.dateTime, DateTime(2026, 11, 10, 8, 5));
    expect(sync.dayKey(local.date), '2026-11-10');
  });

  test('mergeDay preserves multiple break intervals of the same type', () async {
    final db = await AppLocalDatabase.open();
    final sync = CloudSyncService(db);
    final local = day([
      entry(
        id: 'clock-in',
        type: TimeEntryType.clockIn,
        at: DateTime(2026, 11, 10, 8),
      ),
      entry(
        id: 'break-start-1',
        type: TimeEntryType.breakStart,
        at: DateTime(2026, 11, 10, 10),
      ),
      entry(
        id: 'break-end-1',
        type: TimeEntryType.breakEnd,
        at: DateTime(2026, 11, 10, 10, 15),
      ),
    ]);
    final cloud = day([
      entry(
        id: 'break-start-2',
        type: TimeEntryType.breakStart,
        at: DateTime(2026, 11, 10, 12),
      ),
      entry(
        id: 'break-end-2',
        type: TimeEntryType.breakEnd,
        at: DateTime(2026, 11, 10, 12, 30),
      ),
    ]);

    final merged = sync.mergeDay(local, cloud);

    expect(merged.entries, hasLength(5));
    expect(merged.entriesOf(TimeEntryType.breakStart), hasLength(2));
    expect(merged.entriesOf(TimeEntryType.breakEnd), hasLength(2));
    expect(merged.phase, PunchPhase.needBreakStart);
  });
}
