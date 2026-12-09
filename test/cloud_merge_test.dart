import 'package:flutter_test/flutter_test.dart';
import 'package:quero_que_voc_desenvolva/core/cloud/cloud_sync_service.dart';
import 'package:quero_que_voc_desenvolva/core/database/app_local_database.dart';
import 'package:quero_que_voc_desenvolva/core/domain/enums.dart';
import 'package:quero_que_voc_desenvolva/core/domain/models.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('mergeDay keeps newer entry by updatedAt', () async {
    SharedPreferences.setMockInitialValues({});
    final db = await AppLocalDatabase.open();
    final sync = CloudSyncService(db);
    final day = DateTime(2026, 11, 10);
    final local = WorkDay(
      id: 'd1',
      date: day,
      status: DayStatusKind.normal,
      entries: [
        TimeEntry(
          id: 'e1',
          workDayId: 'd1',
          type: TimeEntryType.clockIn,
          dateTime: DateTime(2026, 11, 10, 8),
          createdAt: DateTime(2026, 11, 10, 8),
          updatedAt: DateTime(2026, 11, 10, 8),
          origin: EntryOrigin.automatic,
        ),
      ],
    );
    final cloud = WorkDay(
      id: 'd1',
      date: day,
      status: DayStatusKind.normal,
      entries: [
        TimeEntry(
          id: 'e1b',
          workDayId: 'd1',
          type: TimeEntryType.clockIn,
          dateTime: DateTime(2026, 11, 10, 8, 5),
          createdAt: DateTime(2026, 11, 10, 8),
          updatedAt: DateTime(2026, 11, 10, 9),
          origin: EntryOrigin.manual,
          edited: true,
        ),
      ],
    );
    final merged = sync.mergeDay(local, cloud);
    expect(merged.entries.single.dateTime.minute, 5);
    expect(sync.dayKey(day), '2026-11-10');
  });
}
