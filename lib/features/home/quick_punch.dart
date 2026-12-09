import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quero_que_voc_desenvolva/core/service/local_notification_service.dart';

import '../../core/domain/enums.dart';
import '../../core/domain/models.dart';
import '../../core/extensions/duration_format.dart';
import '../../core/providers/app_providers.dart';

/// One-tap punch from Home — no confirm sheet; snackbar offers undo.
Future<void> registerQuickPunch(
  BuildContext context,
  WidgetRef ref,
  WorkDay day, {
  TimeEntryType? requestedType,
}) async {
  final type = requestedType ?? day.phase.entryType;
  if (type == null) return;
  await submitPunch(context, ref, type: type, at: DateTime.now());
}

Future<bool> submitPunch(
  BuildContext context,
  WidgetRef ref, {
  required TimeEntryType type,
  required DateTime at,
}) async {
  final notifier = ref.read(workDaysProvider.notifier);
  final container = ProviderScope.containerOf(context, listen: false);
  HapticFeedback.lightImpact();
  final ({TimeEntry? entry, String? error}) result;
  try {
    result = await notifier.registerPunch(type: type, at: at);
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não foi possível salvar a batida.')),
      );
    }
    return false;
  }
  if (!context.mounted) return result.error == null;
  final error = result.error;
  if (error != null) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
    return false;
  }
  final entry = result.entry!;
  final messenger = ScaffoldMessenger.of(context);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text('${type.labelPt} registrada às ${at.asBrTime}.'),
        action: SnackBarAction(
          label: 'Desfazer',
          onPressed: () async {
            TimeEntry? undone;
            try {
              undone = await notifier.undoPunch(entry);
            } catch (_) {
              // Report failed writes using the same feedback as stale actions.
            }
            if (!messenger.mounted) return;
            if (undone == null) {
              messenger.showSnackBar(
                const SnackBar(
                  content: Text('Não foi possível desfazer esta batida.'),
                ),
              );
              return;
            }
            await _resyncReminders(container);
          },
        ),
      ),
    );
  unawaited(_resyncReminders(container));
  return true;
}

Future<void> _resyncReminders(ProviderContainer ref) async {
  final settings = ref.read(settingsProvider).valueOrNull;
  final today = ref.read(todayProvider).valueOrNull;
  if (settings != null) {
    await LocalNotificationService.instance.resync(settings, today: today);
  }
}
