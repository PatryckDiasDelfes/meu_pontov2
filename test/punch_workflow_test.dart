import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quero_que_voc_desenvolva/core/domain/enums.dart';
import 'package:quero_que_voc_desenvolva/core/domain/models.dart';
import 'package:quero_que_voc_desenvolva/core/providers/app_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final night = DateTime(2025, 2, 10, 22);
  final morning = DateTime(2025, 2, 11, 6);

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'turno após meia-noite mantém atribuição e permite desfazer a saída',
    () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final db = await container.read(databaseProvider.future);
      await db.saveSettings(db.readSettings().copyWith(allowOvernight: true));
      final workDays = container.read(workDaysProvider.notifier);

      final start = await workDays.registerPunch(
        type: TimeEntryType.clockIn,
        at: night,
      );
      final end = await workDays.registerPunch(
        type: TimeEntryType.clockOut,
        at: morning,
      );

      expect(start.error, isNull);
      expect(end.error, isNull);
      expect(end.entry!.workDayId, start.entry!.workDayId);
      expect(db.readAllDays().single.entries.length, 2);
      expect(
        db.readAudit().where((entry) => entry.action == 'entry_created').length,
        2,
      );
      expect(await workDays.undoPunch(start.entry!), isNull);
      expect(await workDays.undoPunch(end.entry!), isNotNull);
      expect(db.readAllDays().single.entries.single.id, start.entry!.id);
    },
  );

  test(
    'batidas simultâneas preservam uma única entrada válida e o histórico',
    () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final db = await container.read(databaseProvider.future);
      final workDays = container.read(workDaysProvider.notifier);
      final invalid = await workDays.registerPunch(
        type: TimeEntryType.clockOut,
        at: night,
      );
      expect(invalid.error, isNotNull);
      expect(db.readAllDays(), isEmpty);

      final results = await Future.wait([
        workDays.registerPunch(type: TimeEntryType.clockIn, at: night),
        workDays.registerPunch(type: TimeEntryType.clockIn, at: night),
      ]);
      expect(results.where((result) => result.entry != null).length, 1);
      expect(db.readAllDays().single.entries.length, 1);
      expect(db.readAudit().single.action, 'entry_created');
    },
  );

  test('desativar jornada noturna não leva a batida ao dia anterior', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final db = await container.read(databaseProvider.future);
    final workDays = container.read(workDaysProvider.notifier);
    await workDays.registerPunch(type: TimeEntryType.clockIn, at: night);
    final result = await workDays.registerPunch(
      type: TimeEntryType.clockOut,
      at: morning,
    );
    expect(result.error, isNotNull);
    expect(db.readAllDays().single.entries.length, 1);
  });

  test(
    'mês fechado bloqueia exclusão, restauração, status e férias',
    () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final db = await container.read(databaseProvider.future);
      final workDays = container.read(workDaysProvider.notifier);
      final date = DateTime(2025, 2, 10);
      final day = await workDays.ensureDate(date);
      final restoreDay = await workDays.ensureDate(DateTime(2025, 2, 11));
      final result = await workDays.registerPunch(
        type: TimeEntryType.clockIn,
        at: DateTime(2025, 2, 10, 8),
      );
      final entryToRestore = TimeEntry(
        id: 'late-restore',
        workDayId: restoreDay.id,
        type: TimeEntryType.clockIn,
        dateTime: DateTime(2025, 2, 11, 8),
        createdAt: DateTime(2025, 2, 11, 8),
        updatedAt: DateTime(2025, 2, 11, 8),
      );
      expect(result.entry, isNotNull);
      await db.closeMonth(
        ClosedMonth(
          yearMonth: '2025-02',
          closedAt: DateTime(2025, 3, 1),
          summary: const {},
        ),
      );

      expect(
        await workDays.deleteEntry(
          dayId: day.id,
          type: TimeEntryType.clockIn,
        ),
        isNull,
      );
      await workDays.restoreEntry(restoreDay, entryToRestore);
      await workDays.updateDayMeta(
        dayId: day.id,
        status: DayStatusKind.absence,
        note: 'Alteração não permitida',
      );
      await workDays.markVacationRange(
        DateTime(2025, 2, 10),
        DateTime(2025, 2, 12),
      );

      expect(db.dayById(day.id)!.entries, hasLength(1));
      expect(db.dayById(restoreDay.id)!.entries, isEmpty);
      expect(db.dayById(day.id)!.status, DayStatusKind.normal);
      expect(db.dayById(day.id)!.note, isNull);
      expect(db.dayByDate(DateTime(2025, 2, 12)), isNull);
      expect(db.isMonthClosed(2025, 2), isTrue);
    },
  );
}
