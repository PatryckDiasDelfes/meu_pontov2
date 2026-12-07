import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ui/meu_ponto_app_bar.dart';

import '../../core/domain/enums.dart';
import '../../core/domain/models.dart';
import '../../core/extensions/duration_format.dart';
import '../../core/providers/app_providers.dart';
import '../../motion/app_reveal.dart';
import '../../theme/app_chrome.dart';
import '../../theme/app_colors.dart';
import '../../ui/outlined_tile.dart';

class ExitSimulatorScreen extends ConsumerStatefulWidget {
  const ExitSimulatorScreen({super.key});

  @override
  ConsumerState<ExitSimulatorScreen> createState() =>
      _ExitSimulatorScreenState();
}

class _ExitSimulatorScreenState extends ConsumerState<ExitSimulatorScreen> {
  TimeOfDay _exit = TimeOfDay.now();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final day = ref.watch(todayProvider).valueOrNull;
    final settings =
        ref.watch(settingsProvider).valueOrNull ??
        UserSettings(schedules: UserSettings.defaultSchedules());
    final calc = ref.watch(calcProvider);
    final bank = ref.watch(bankTotalProvider);

    final now = DateTime.now();
    final exitAt = DateTime(
      now.year,
      now.month,
      now.day,
      _exit.hour,
      _exit.minute,
    );
    final workDay =
        day ??
        WorkDay(id: 'tmp', date: now.dateOnly, status: DayStatusKind.normal);
    final sim = calc.simulateExit(workDay, settings, exitAt);
    final bankAfter =
        bank - calc.dailyBalance(workDay, settings).balance + sim.balance;

    return ChromeScope(
      top: colors.background,
      bottom: colors.background,
      child: Scaffold(
        appBar: meuPontoAppBar(context, title: 'Simular saída'),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            AppReveal(
              index: 0,
              child: Text(
                'Se eu sair às…',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            const SizedBox(height: 16),
            AppReveal(
              index: 1,
              child: OutlinedTile(
                onTap: () async {
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: _exit,
                    builder: (context, child) => MediaQuery(
                      data: MediaQuery.of(
                        context,
                      ).copyWith(alwaysUse24HourFormat: true),
                      child: child!,
                    ),
                  );
                  if (picked != null) setState(() => _exit = picked);
                },
                child: Row(
                  children: [
                    const Icon(Icons.schedule, color: AppColors.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _exit.format(context),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                    Text(
                      'Alterar',
                      style: TextStyle(
                        color: AppColors.primaryDark,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            AppReveal(
              index: 2,
              child: OutlinedTile(
                child: Column(
                  children: [
                    _row('Horas trabalhadas', sim.worked.asHoursMinutes),
                    _row('Saldo do dia', sim.balance.asSignedHoursMinutes),
                    _row('Banco após saída', bankAfter.asSignedHoursMinutes),
                  ],
                ),
              ),
            ),
            if (workDay.entryOf(TimeEntryType.clockIn) == null) ...[
              const SizedBox(height: 12),
              Text(
                'Registre a entrada de hoje para uma simulação mais precisa.',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: colors.muted),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _row(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(child: Text(k)),
          Text(v, style: const TextStyle(fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}
