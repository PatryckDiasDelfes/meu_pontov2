import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/domain/enums.dart';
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
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
      child: PunchConfirmation(
        type: type,
        at: now,
        onConfirm: () => Navigator.pop(ctx, true),
        onCancel: () => Navigator.pop(ctx, false),
      ),
    ),
  );
  if (confirmed != true || !context.mounted) return;
  await submitPunch(context, ref, type: type, at: now);
}

class PunchConfirmation extends StatelessWidget {
  const PunchConfirmation({
    required this.type,
    required this.onConfirm,
    required this.onCancel,
    this.at,
    this.saving = false,
    super.key,
  });

  final TimeEntryType type;
  final DateTime? at;
  final bool saving;
  final VoidCallback? onConfirm;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final at = this.at;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Registrar ${type.labelPt.toLowerCase()}?',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        Text(
          at == null
              ? 'O horário será registrado na confirmação.'
              : 'Horário: ${at.asBrTime}',
          style: Theme.of(
            context,
          ).textTheme.bodyLarge?.copyWith(color: colors.muted),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: onConfirm,
          child: Text(saving ? 'Salvando…' : 'Confirmar'),
        ),
        const SizedBox(height: 8),
        AppPressable(
          onTap: onCancel,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              'Cancelar',
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(color: colors.muted),
            ),
          ),
        ),
      ],
    );
  }
}
