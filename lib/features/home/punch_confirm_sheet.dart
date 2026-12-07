import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/domain/models.dart';
import '../../core/extensions/duration_format.dart';
import '../../motion/app_pressable.dart';
import '../../theme/app_colors.dart';
import 'quick_punch.dart';

Future<void> showPunchConfirmSheet(
  BuildContext context,
  WidgetRef ref,
  WorkDay day,
) async {
  final type = day.phase.entryType;
  if (type == null) return;
  final now = DateTime.now();
  final confirmed = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    builder: (ctx) {
      final colors = AppColors.of(ctx);
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Registrar ${type.labelPt.toLowerCase()}?',
              style: Theme.of(ctx).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'Horário: ${now.asBrTime}',
              style: Theme.of(
                ctx,
              ).textTheme.bodyLarge?.copyWith(color: colors.muted),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirmar'),
            ),
            const SizedBox(height: 8),
            AppPressable(
              onTap: () => Navigator.pop(ctx, false),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  'Cancelar',
                  textAlign: TextAlign.center,
                  style: Theme.of(
                    ctx,
                  ).textTheme.titleSmall?.copyWith(color: colors.muted),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
  if (confirmed != true || !context.mounted) return;
  await submitPunch(context, ref, type: type, at: now);
}
