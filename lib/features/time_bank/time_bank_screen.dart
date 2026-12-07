import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ui/meu_ponto_app_bar.dart';

import '../../core/domain/enums.dart';
import '../../core/domain/models.dart';
import '../../core/extensions/duration_format.dart';
import '../../core/providers/app_providers.dart';
import '../../motion/app_count_up.dart';
import '../../motion/app_progress.dart';
import '../../motion/app_reveal.dart';
import '../../theme/app_chrome.dart';
import '../../theme/app_colors.dart';
import '../../ui/outlined_tile.dart';

class TimeBankScreen extends ConsumerWidget {
  const TimeBankScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final days = ref.watch(workDaysProvider).valueOrNull ?? [];
    final settings =
        ref.watch(settingsProvider).valueOrNull ??
        UserSettings(schedules: UserSettings.defaultSchedules());
    final calc = ref.watch(calcProvider);
    final now = DateTime.now();
    WorkDay? today;
    for (final d in days) {
      if (d.dateOnly == now.dateOnly) {
        today = d;
        break;
      }
    }
    final todayBal = today == null
        ? Duration.zero
        : calc.dailyBalance(today, settings).balance;

    final weekStart = now.dateOnly.subtract(Duration(days: now.weekday - 1));
    final weekDays = days.where(
      (d) =>
          !d.dateOnly.isBefore(weekStart) && !d.dateOnly.isAfter(now.dateOnly),
    );
    var week = Duration.zero;
    for (final d in weekDays) {
      if (d.phase == PunchPhase.completed) {
        week += calc.dailyBalance(d, settings).balance;
      }
    }

    final monthDays = days.where(
      (d) => d.date.year == now.year && d.date.month == now.month,
    );
    var month = Duration.zero;
    for (final d in monthDays) {
      if (d.phase == PunchPhase.completed) {
        month += calc.dailyBalance(d, settings).balance;
      }
    }

    final total = calc.accumulateBank(days: days, settings: settings);
    final goal = settings.bankGoal;
    final goalMonth = settings.bankGoalMonth;
    final currentKey = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final showGoal = goal != null && goalMonth == currentKey;

    final remainingWorkDays = () {
      var count = 0;
      var cursor = now.dateOnly.add(const Duration(days: 1));
      final last = DateTime(now.year, now.month + 1, 0);
      while (!cursor.isAfter(last)) {
        if (settings.scheduleFor(cursor).isWorkDay) count++;
        cursor = cursor.add(const Duration(days: 1));
      }
      return count;
    }();
    final suggestion = calc.compensationSuggestion(
      bank: total,
      remainingWorkDays: remainingWorkDays,
    );

    return ChromeScope(
      top: colors.background,
      bottom: colors.background,
      child: Scaffold(
        appBar: meuPontoAppBar(context, title: 'Banco de horas'),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            AppReveal(
              index: 0,
              child: OutlinedTile(
                child: Column(
                  children: [
                    Text(
                      'Total acumulado',
                      style: Theme.of(
                        context,
                      ).textTheme.labelLarge?.copyWith(color: colors.muted),
                    ),
                    const SizedBox(height: 8),
                    AppCountUp(
                      value: total.inMinutes.toDouble(),
                      format: (v) =>
                          Duration(minutes: v.round()).asSignedHoursMinutes,
                      style: Theme.of(context).textTheme.displaySmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: total.isNegative
                            ? colors.danger
                            : colors.success,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            AppReveal(
              index: 1,
              child: Row(
                children: [
                  Expanded(
                    child: _Mini(
                      label: 'Hoje',
                      value: todayBal.asSignedHoursMinutes,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _Mini(
                      label: 'Semana',
                      value: week.asSignedHoursMinutes,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _Mini(
                      label: 'Mês',
                      value: month.asSignedHoursMinutes,
                    ),
                  ),
                ],
              ),
            ),
            if (showGoal) ...[
              const SizedBox(height: 16),
              AppReveal(
                index: 2,
                child: OutlinedTile(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Meta do mês',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 8),
                      AppProgressRing(
                        value: (month.inMinutes / goal.inMinutes)
                            .clamp(0.0, 1.0)
                            .toDouble(),
                        size: 88,
                        color: AppColors.primary,
                        track: colors.line,
                        child: Text(
                          '${((month.inMinutes / goal.inMinutes) * 100).clamp(0, 100).round()}%',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text('Meta ${goal.asSignedHoursMinutes}'),
                      Text('Atual ${month.asSignedHoursMinutes}'),
                      Text(
                        'Faltam ${(goal - month).asSignedHoursMinutes}',
                        style: TextStyle(color: AppColors.primaryDark),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (total.isNegative && remainingWorkDays > 0) ...[
              const SizedBox(height: 16),
              AppReveal(
                index: 3,
                child: OutlinedTile(
                  color: AppColors.primaryWash,
                  borderColor: AppColors.primaryLight,
                  child: Text(
                    'Para zerar o banco até o fim do mês: cerca de ${suggestion.asHoursMinutes} a mais por dia útil restante ($remainingWorkDays dias).',
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            AppReveal(
              index: 4,
              child: OutlinedTile(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Histórico recente',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    ...days.reversed.take(10).map((d) {
                      final bal = calc.dailyBalance(d, settings);
                      if (d.phase != PunchPhase.completed) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                d.date.asBrDate,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              bal.balance.asSignedHoursMinutes,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: bal.balance.isNegative
                                    ? colors.danger
                                    : colors.success,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () async {
                final minutes = await showDialog<int>(
                  context: context,
                  builder: (ctx) {
                    final ctrl = TextEditingController(text: '300');
                    return AlertDialog(
                      title: const Text('Meta do mês (minutos)'),
                      content: TextField(
                        controller: ctrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          hintText: 'Ex.: 300 = +5h',
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Cancelar'),
                        ),
                        FilledButton(
                          onPressed: () =>
                              Navigator.pop(ctx, int.tryParse(ctrl.text)),
                          child: const Text('Salvar'),
                        ),
                      ],
                    );
                  },
                );
                if (minutes == null) return;
                await ref
                    .read(settingsProvider.notifier)
                    .save(
                      settings.copyWith(
                        bankGoal: Duration(minutes: minutes),
                        bankGoalMonth: currentKey,
                      ),
                    );
              },
              child: const Text('Definir meta do mês'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Mini extends StatelessWidget {
  const _Mini({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return OutlinedTile(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Text(
            value,
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          Text(label, style: Theme.of(context).textTheme.labelSmall),
        ],
      ),
    );
  }
}
