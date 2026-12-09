import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/domain/enums.dart';
import '../../core/domain/models.dart';
import '../../core/extensions/duration_format.dart';
import '../../core/providers/admin_providers.dart';
import '../../core/providers/app_providers.dart';

const _channel = MethodChannel('meu_ponto/punch_widget');

final punchWidgetSyncProvider = Provider<void>((ref) {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;

  final settings = ref.watch(settingsProvider).valueOrNull;
  final session = ref.watch(sessionUserProvider);
  final db = ref.watch(databaseProvider).valueOrNull;
  final days = ref.watch(workDaysProvider);
  final now = DateTime.now();
  final accountAllowed =
      session.hasValue && (session.valueOrNull?.canUseApp ?? true);
  final day = db != null && days.hasValue && settings != null
      ? punchDayFor(db.dayByDate, now, allowOvernight: settings.allowOvernight)
      : null;
  final snapshot = punchWidgetSnapshot(
    day,
    now,
    showDetails:
        db != null &&
        days.hasValue &&
        accountAllowed &&
        settings?.onboardingDone == true &&
        settings?.securityEnabled == false,
  );
  unawaited(_publish(snapshot));

  final lifecycle = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(lifecycle.dispose);
});

Map<String, Object?> punchWidgetSnapshot(
  WorkDay? day,
  DateTime now, {
  required bool showDetails,
}) {
  if (!showDetails) return const {};
  final phase = day?.phase ?? PunchPhase.needClockIn;
  final last = day?.chronologicalEntries.lastOrNull;
  var validUntil = DateTime(now.year, now.month, now.day + 1);
  if (day != null && day.dateOnly != now.dateOnly) {
    final start = day.entryOf(TimeEntryType.clockIn)?.dateTime;
    final cutoff = start?.add(const Duration(days: 1));
    if (cutoff != null && cutoff.isBefore(validUntil)) validUntil = cutoff;
  }
  return {
    'label': phase.buttonLabel,
    'lastPunch': last?.dateTime.asBrTime,
    'validUntil': validUntil.millisecondsSinceEpoch,
  };
}

Future<void> _publish(Map<String, Object?> snapshot) async {
  try {
    await _channel.invokeMethod<void>('publish', snapshot);
  } on PlatformException catch (error) {
    debugPrint('Não foi possível atualizar o widget de ponto: ${error.code}');
  } on MissingPluginException {
    // The launcher integration is only available in the Android host.
  }
}
