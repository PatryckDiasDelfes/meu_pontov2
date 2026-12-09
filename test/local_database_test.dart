import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:quero_que_voc_desenvolva/core/database/app_local_database.dart';
import 'package:quero_que_voc_desenvolva/core/domain/enums.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final originalDate = DateTime(2025, 2, 10);

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'rejeita backup inválido antes de substituir dados existentes',
    () async {
      final db = await AppLocalDatabase.open();
      final original = await db.ensureDay(originalDate);
      final backup = db.exportBackup()
        ..['workDays'] = <Object>[]
        ..['holidays'] = ['feriado inválido'];

      await expectLater(db.previewBackup(backup), throwsFormatException);
      await expectLater(db.restoreBackup(backup), throwsFormatException);
      await expectLater(db.restoreBackup({}), throwsFormatException);
      await expectLater(
        db.restoreBackup({...db.exportBackup(), 'schemaVersion': 2}),
        throwsFormatException,
      );

      final reopened = await AppLocalDatabase.open();
      expect(reopened.readAllDays().single.id, original.id);
    },
  );

  test(
    'lê dados persistidos pela versão anterior e restaura seu backup',
    () async {
      final initial = await AppLocalDatabase.open();
      final original = await initial.ensureDay(originalDate);
      final settings = initial.readSettings().copyWith(displayName: 'Ana');
      final legacyBackup = <String, dynamic>{
        'settings': settings.toJson(),
        'workDays': [original.toJson()],
      };

      SharedPreferences.setMockInitialValues({
        'mp_schema_version': 1,
        'mp_settings': jsonEncode(settings.toJson()),
        'mp_work_days': jsonEncode(legacyBackup['workDays']),
      });
      final db = await AppLocalDatabase.open();
      expect(db.readSettings().displayName, 'Ana');
      expect(db.readAllDays().single.id, original.id);

      await db.ensureDay(DateTime(2025, 2, 11));
      expect((await db.previewBackup(legacyBackup)).records, 1);
      await db.restoreBackup(legacyBackup);
      final reopened = await AppLocalDatabase.open();
      expect(reopened.readSettings().displayName, 'Ana');
      expect(reopened.readAllDays().single.id, original.id);
      expect(reopened.readAudit().first.action, 'backup_restored');
    },
  );

  test(
    'preserva alterações concorrentes e evita duplicar o mesmo dia',
    () async {
      final db = await AppLocalDatabase.open();
      final result = await Future.wait([
        db.ensureDay(originalDate),
        db.ensureDay(originalDate),
        db.ensureDay(DateTime(2025, 2, 11)),
      ]);
      expect(result[0].id, result[1].id);
      expect(db.readAllDays().length, 2);
      expect((await AppLocalDatabase.open()).readAllDays().length, 2);
    },
  );

  test(
    'backup omite o bloqueio e a restauração preserva o PIN do aparelho',
    () async {
      final db = await AppLocalDatabase.open();
      final settings = db.readSettings();
      final backup = db.exportBackup();
      final backupSettings = backup['settings'] as Map<String, dynamic>;
      backupSettings['securityEnabled'] = true;
      backupSettings['useBiometrics'] = true;

      await db.restoreBackup(backup);
      expect(db.readSettings().securityEnabled, isFalse);

      await db.saveSettings(
        settings.copyWith(securityEnabled: true, useBiometrics: true),
      );
      await db.restoreBackup({...backup, 'settings': settings.toJson()});
      expect(db.readSettings().securityEnabled, isTrue);
      expect(db.readSettings().useBiometrics, isTrue);
      expect(
        (db.exportBackup()['settings'] as Map)['securityEnabled'],
        isFalse,
      );
    },
  );

  test(
    'índices acompanham férias, restauração e limpeza sem deixar dias antigos',
    () async {
      final db = await AppLocalDatabase.open();
      final original = await db.ensureDay(originalDate);
      await db.upsertDay(original.copyWith(note: 'observação preservada'));
      final backup = db.exportBackup();
      final end = DateTime(2025, 2, 12);

      await db.markVacationRange(originalDate, end, auditDetail: 'três dias');
      final during = db.readAllDays();
      expect(
        during.map((day) => day.status),
        everyElement(DayStatusKind.vacation),
      );
      expect(during, hasLength(3));
      expect(db.dayById(original.id)?.note, 'observação preservada');
      expect(db.dayByDate(end)?.status, DayStatusKind.vacation);
      expect(db.readAudit().single.action, 'vacation_range');

      await db.restoreBackup(backup);
      expect(db.dayByDate(end), isNull);
      expect(db.dayById(original.id)?.status, DayStatusKind.normal);
      expect(during, hasLength(3));

      await db.wipeAll();
      expect(db.dayById(original.id), isNull);
      expect(db.dayByDate(originalDate), isNull);
      expect((await AppLocalDatabase.open()).readAllDays(), isEmpty);
    },
  );
}
