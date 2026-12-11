import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quero_que_voc_desenvolva/core/service/export_service.dart';

import '../../ui/meu_ponto_app_bar.dart';
import 'package:intl/intl.dart';

import '../../core/domain/enums.dart';
import '../../core/domain/models.dart';
import '../../core/extensions/duration_format.dart';
import '../../core/providers/app_providers.dart';
import '../../motion/app_reveal.dart';
import '../../theme/app_chrome.dart';
import '../../theme/app_colors.dart';
import '../../ui/outlined_tile.dart';

class MonthCloseScreen extends ConsumerStatefulWidget {
  const MonthCloseScreen({super.key});

  @override
  ConsumerState<MonthCloseScreen> createState() => _MonthCloseScreenState();
}

class _MonthCloseScreenState extends ConsumerState<MonthCloseScreen> {
  late DateTime _month;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final days = ref.watch(workDaysProvider).valueOrNull ?? [];
    final settings =
        ref.watch(settingsProvider).valueOrNull ??
        UserSettings(schedules: UserSettings.defaultSchedules());
    final calc = ref.watch(calcProvider);
    final dbAsync = ref.watch(databaseProvider);
    final title = DateFormat('MMMM yyyy', 'pt_BR').format(_month);
    final monthDays = days
        .where(
          (d) => d.date.year == _month.year && d.date.month == _month.month,
        )
        .toList();

    final incomplete = <String>[];
    final missing = <String>[];
    final last = DateTime(_month.year, _month.month + 1, 0);
    for (var d = 1; d <= last.day; d++) {
      final date = DateTime(_month.year, _month.month, d);
      if (date.isAfter(DateTime.now().dateOnly)) continue;
      WorkDay? day;
      for (final x in monthDays) {
        if (x.dateOnly == date) {
          day = x;
          break;
        }
      }
      if (!calc.hasExpectedWork(day, date, settings)) continue;
      if (day == null || day.entryOf(TimeEntryType.clockIn) == null) {
        if (day?.status.isExempt != true) {
          missing.add(date.asBrDate);
        }
      } else if (calc.isIncomplete(day)) {
        incomplete.add(date.asBrDate);
      }
    }

    var expected = Duration.zero;
    var worked = Duration.zero;
    var overtime = Duration.zero;
    var negative = Duration.zero;
    var workedDays = 0;
    var absences = 0;
    var dayOffs = 0;
    var holidays = 0;
    var medical = 0;
    for (final d in monthDays) {
      final bal = calc.dailyBalance(d, settings);
      if (d.status == DayStatusKind.absence) absences++;
      if (d.status == DayStatusKind.dayOff) dayOffs++;
      if (d.status == DayStatusKind.holiday) holidays++;
      if (d.status == DayStatusKind.medicalLeave) medical++;
      if (d.phase == PunchPhase.completed) {
        workedDays++;
        expected += bal.expected;
        worked += bal.worked;
        if (bal.balance.isNegative) {
          negative += -bal.balance;
        } else {
          overtime += bal.balance;
        }
      }
    }
    final monthBank = overtime - negative;
    final total = calc.accumulateBank(days: days, settings: settings);
    final key = '${_month.year}-${_month.month.toString().padLeft(2, '0')}';
    final closed =
        dbAsync.valueOrNull?.isMonthClosed(_month.year, _month.month) ?? false;

    return ChromeScope(
      top: colors.background,
      bottom: colors.background,
      child: Scaffold(
        appBar: meuPontoAppBar(context, title: 'Fechar mês'),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              '${title[0].toUpperCase()}${title.substring(1)}',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            if (closed)
              OutlinedTile(
                color: AppColors.primaryWash,
                child: const Text('Este mês está FECHADO.'),
              ),
            const SizedBox(height: 12),
            AppReveal(
              index: 0,
              child: OutlinedTile(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Verificação',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      incomplete.isEmpty
                          ? 'Sem registros incompletos.'
                          : 'Incompletos: ${incomplete.join(', ')}',
                      style: TextStyle(
                        color: incomplete.isEmpty
                            ? colors.success
                            : colors.warning,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      missing.isEmpty
                          ? 'Todos os dias úteis têm registro ou status especial.'
                          : 'Dias úteis sem registro: ${missing.take(8).join(', ')}${missing.length > 8 ? '…' : ''}',
                      style: TextStyle(
                        color: missing.isEmpty ? colors.success : colors.danger,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            AppReveal(
              index: 1,
              child: OutlinedTile(
                color: AppColors.primaryWash,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Resumo do banco',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Banco do mês',
                      style: Theme.of(
                        context,
                      ).textTheme.labelMedium?.copyWith(color: colors.muted),
                    ),
                    Text(
                      monthBank.asSignedHoursMinutes,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppColors.primaryDark,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Acumulado: ${total.asSignedHoursMinutes}',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            AppReveal(
              index: 2,
              child: OutlinedTile(
                child: Column(
                  children: [
                    _kv('Horas previstas', expected.asHoursMinutes),
                    _kv('Horas trabalhadas', worked.asHoursMinutes),
                    _kv('Horas extras', overtime.asHoursMinutes),
                    _kv('Horas negativas', negative.asHoursMinutes),
                    _kv('Dias trabalhados', '$workedDays'),
                    _kv('Faltas', '$absences'),
                    _kv('Folgas', '$dayOffs'),
                    _kv('Feriados', '$holidays'),
                    _kv('Atestados', '$medical'),
                    _kv('Incompletos', '${incomplete.length}'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            AppReveal(
              index: 3,
              child: OutlinedTile(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Exportar espelho',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Gere PDF ou CSV com o mês e o banco de horas para guardar ou enviar.',
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: colors.muted),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.tonal(
                      onPressed: () async {
                        final export = ExportService(calc);
                        final label =
                            '${_month.year}-${_month.month.toString().padLeft(2, '0')}';
                        await export.sharePdf(
                          days: monthDays,
                          settings: settings,
                          title: label,
                          monthBank: monthBank,
                          totalBank: total,
                        );
                      },
                      child: const Text('Exportar PDF'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () async {
                        final export = ExportService(calc);
                        final label =
                            '${_month.year}-${_month.month.toString().padLeft(2, '0')}';
                        await export.shareCsv(
                          days: monthDays,
                          settings: settings,
                          title: 'ponto-$label',
                        );
                      },
                      child: const Text('Exportar CSV'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (!closed)
              FilledButton(
                onPressed: () async {
                  final db = await ref.read(databaseProvider.future);
                  await db.closeMonth(
                    ClosedMonth(
                      yearMonth: key,
                      closedAt: DateTime.now(),
                      summary: {
                        'worked': worked.inMinutes,
                        'expected': expected.inMinutes,
                        'monthBank': monthBank.inMinutes,
                      },
                    ),
                  );
                  await db.addAudit('month_closed', detail: key);
                  if (!context.mounted) return;
                  setState(() {});
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(const SnackBar(content: Text('Mês fechado.')));
                },
                child: const Text('Fechar mês'),
              )
            else
              OutlinedButton(
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Reabrir mês?'),
                      content: const Text(
                        'Este mês já foi fechado. Deseja reabrir?',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Não'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Reabrir'),
                        ),
                      ],
                    ),
                  );
                  if (ok != true) return;
                  final db = await ref.read(databaseProvider.future);
                  await db.reopenMonth(key);
                  await db.addAudit('month_reopened', detail: key);
                  if (!context.mounted) return;
                  setState(() {});
                },
                child: const Text('Reabrir mês'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _kv(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(k)),
          Text(v, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
