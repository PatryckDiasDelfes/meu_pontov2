import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../domain/enums.dart';
import '../domain/models.dart';

/// Local reminders for clock-in / break / return / clock-out.
/// Web preview is a no-op; native schedules daily alarms when enabled.
class LocalNotificationService {
  LocalNotificationService._();
  static final instance = LocalNotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _ready = false;

  Future<void> init() async {
    if (kIsWeb) {
      _ready = false;
      return;
    }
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
      _ready = true;
    } catch (e, st) {
      _ready = false;
      debugPrint('Local notifications unavailable: $e\n$st');
    }
  }

  Future<void> resync(UserSettings settings, {WorkDay? today}) async {
    if (!_ready) return;
    await _plugin.cancelAll();
    if (!settings.notificationsEnabled) return;

    final now = DateTime.now();
    final schedule = settings.scheduleFor(now);
    if (!schedule.isWorkDay) return;

    final skip = <TimeEntryType>{};
    if (today != null) {
      for (final t in TimeEntryType.values) {
        if (today.entryOf(t) != null) skip.add(t);
      }
    }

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

    for (final slot in slots) {
      if (skip.contains(slot.type)) continue;
      final parts = slot.hhmm.split(':');
      final hour = int.tryParse(parts[0]) ?? 8;
      final minute = int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0;
      await _scheduleDaily(
        id: slot.id,
        title: slot.title,
        body: slot.body,
        hour: hour,
        minute: minute,
      );
    }
  }

  Future<void> _scheduleDaily({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
  }) async {
    final when = _nextInstance(hour, minute);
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
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  tz.TZDateTime _nextInstance(int hour, int minute) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (!scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }
}
