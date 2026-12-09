import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../domain/enums.dart';
import '../domain/flexible_schedule_models.dart';
import '../domain/models.dart';

/// Local reminders for clock-in / break / return / clock-out.
/// Web preview is a no-op; native schedules daily alarms when enabled.
class LocalNotificationService {
  LocalNotificationService._();
  static final instance = LocalNotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  late final Future<bool> _ready = _init();
  Future<void> _pendingSync = Future<void>.value();

  Future<bool> _init() async {
    try {
      tzdata.initializeTimeZones();
      try {
        tz.setLocalLocation(tz.getLocation('America/Sao_Paulo'));
      } catch (_) {
        tz.setLocalLocation(tz.UTC);
      }
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      const ios = DarwinInitializationSettings();
      await _plugin.initialize(
        const InitializationSettings(android: android, iOS: ios),
      );
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
      return true;
    } catch (e, st) {
      debugPrint('Local notifications unavailable: $e\n$st');
      return false;
    }
  }

  Future<void> resync(UserSettings settings, {WorkDay? today}) {
    if (kIsWeb) return Future<void>.value();
    _pendingSync = _pendingSync.then((_) async {
      if (!await _ready) return;
      try {
        await _reschedule(settings, today: today);
      } catch (error) {
        debugPrint('Não foi possível atualizar os lembretes locais: $error');
      }
    });
    return _pendingSync;
  }

  Future<void> _reschedule(UserSettings settings, {WorkDay? today}) async {
    await _plugin.cancelAll();
    if (!settings.notificationsEnabled) return;

    final now = tz.TZDateTime.now(tz.local);
    final flexible = settings.flexibleSchedule;
    final slots =
        <
          ({int id, String title, String body, String hhmm, TimeEntryType type})
        >[
          (
            id: 101,
            title: 'Hora de entrar',
            body: 'Registre a entrada no Meu Ponto.',
            hhmm: settings.remindClockIn ?? '08:00',
            type: TimeEntryType.clockIn,
          ),
          (
            id: 102,
            title: 'Hora do intervalo',
            body: 'Registre o início do intervalo.',
            hhmm: settings.remindBreak ?? '12:00',
            type: TimeEntryType.breakStart,
          ),
          (
            id: 103,
            title: 'Retorno do intervalo',
            body: 'Registre o retorno ao expediente.',
            hhmm: settings.remindReturn ?? '13:00',
            type: TimeEntryType.breakEnd,
          ),
          (
            id: 104,
            title: 'Hora de sair',
            body: 'Registre a saída no Meu Ponto.',
            hhmm: settings.remindClockOut ?? '18:00',
            type: TimeEntryType.clockOut,
          ),
        ];

    // Four reminders per day stay below the iOS pending notification limit.
    for (var offset = 0; offset < 14; offset++) {
      final date = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day + offset,
      );
      final isWorkDay = flexible == null
          ? settings.scheduleFor(date).isWorkDay
          : flexible.resolve(date)?.kind == ScheduledDayKind.work;
      if (!isWorkDay) continue;

      for (final slot in slots) {
        if (offset == 0 && today?.entryOf(slot.type) != null) continue;
        final parts = slot.hhmm.split(':');
        if (parts.length != 2) continue;
        final hour = int.tryParse(parts[0]);
        final minute = int.tryParse(parts[1]);
        if (hour == null ||
            hour < 0 ||
            hour > 23 ||
            minute == null ||
            minute < 0 ||
            minute > 59) {
          continue;
        }
        final when = tz.TZDateTime(
          tz.local,
          date.year,
          date.month,
          date.day,
          hour,
          minute,
        );
        if (!when.isAfter(now)) continue;
        await _schedule(
          id: slot.id + offset * slots.length,
          title: slot.title,
          body: slot.body,
          when: when,
        );
      }
    }
  }

  Future<void> _schedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime when,
  }) async {
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      when,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'meu_ponto_reminders',
          'Lembretes de ponto',
          channelDescription: 'Avisos de entrada, intervalo e saída',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }
}
