import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quero_que_voc_desenvolva/core/service/local_notification_service.dart';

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
  final now = DateTime.now();
  HapticFeedback.lightImpact();
  final error = await ref
      .read(workDaysProvider.notifier)
      .registerPunch(type: type, at: now);
  if (!context.mounted) return;
  if (error != null) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
    return;
  }
  final settings = ref.read(settingsProvider).valueOrNull;
  final today = ref.read(todayProvider).valueOrNull ?? day;
  if (settings != null) {
    await LocalNotificationService.instance.resync(settings, today: today);
  }
  if (!context.mounted) return;
  final current = ref.read(todayProvider).valueOrNull ?? day;
  final recorded = current.chronologicalEntries.last;
  final entryId = recorded.dateTime == now ? recorded.id : null;
  final label = type.labelPt;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text('$label registrada às ${now.asBrTime}.'),
      action: SnackBarAction(
        label: 'Desfazer',
        onPressed: () async {
          if (entryId != null) {
            await ref.read(workDaysProvider.notifier).deleteEntryById(
              dayId: day.id,
              entryId: entryId,
            );
          }
          final s = ref.read(settingsProvider).valueOrNull;
          final d = ref.read(todayProvider).valueOrNull;
          if (s != null) {
            await LocalNotificationService.instance.resync(s, today: d);
          }
        },
      ),
    ),
  );
}
