import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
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

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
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
    final export = ExportService(calc);
    final monthDays =
        days
            .where(
              (d) => d.date.year == _month.year && d.date.month == _month.month,
            )
            .toList()
          ..sort((a, b) => a.date.compareTo(b.date));

    var workedDays = 0;
    var complete = 0;
    var incomplete = 0;
    var expected = Duration.zero;
    var worked = Duration.zero;
    var overtime = Duration.zero;
    var negative = Duration.zero;
    var absences = 0;
    var dayOffs = 0;
    var holidays = 0;
    var medical = 0;
    var maxW = Duration.zero;
    var minW = const Duration(hours: 99);

    for (final d in monthDays) {
      final bal = calc.dailyBalance(d, settings);
      if (d.status == DayStatusKind.absence) absences++;
      if (d.status == DayStatusKind.dayOff) dayOffs++;
      if (d.status == DayStatusKind.holiday) holidays++;
      if (d.status == DayStatusKind.medicalLeave) medical++;
      if (d.status.countsAsWorked && d.entryOf(TimeEntryType.clockIn) != null) {
        workedDays++;
        expected += bal.expected;
        worked += bal.worked;
        if (bal.balance.isNegative) {
          negative += -bal.balance;
        } else {
          overtime += bal.balance;
        }
        if (bal.worked > maxW) maxW = bal.worked;
        if (bal.worked < minW) minW = bal.worked;
      }
      if (bal.incomplete) incomplete++;
      if (d.phase == PunchPhase.completed) complete++;
    }
    if (minW.inHours >= 99) minW = Duration.zero;
    final monthBank = overtime - negative;
    final totalBank = calc.accumulateBank(days: days, settings: settings);
    final avg = workedDays == 0
        ? Duration.zero
        : Duration(minutes: worked.inMinutes ~/ workedDays);
    final title = export.monthTitle(_month.year, _month.month);

    // Annual strip
    final year = _month.year;
    final annual = <String, Duration>{};
    for (var m = 1; m <= 12; m++) {
      final md = days.where((d) => d.date.year == year && d.date.month == m);
      var bal = Duration.zero;
      for (final d in md) {
        if (d.phase == PunchPhase.completed) {
          bal += calc.dailyBalance(d, settings).balance;
        }
      }
      annual[DateFormat('MMM', 'pt_BR').format(DateTime(year, m))] = bal;
    }

    return ChromeScope(
      top: colors.background,
      bottom: colors.background,
      child: Scaffold(
        appBar: meuPontoAppBar(context, title: 'Relatórios'),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            AppReveal(
              index: 0,
              child: OutlinedTile(
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => setState(() {
                        _month = DateTime(_month.year, _month.month - 1);
                      }),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Expanded(
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      onPressed: () => setState(() {
                        _month = DateTime(_month.year, _month.month + 1);
                      }),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            AppReveal(
              index: 1,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _Stat(label: 'Dias trabalhados', value: '$workedDays'),
                  _Stat(label: 'Completos', value: '$complete'),
                  _Stat(label: 'Incompletos', value: '$incomplete'),
                  _Stat(label: 'Previstas', value: expected.asHoursMinutes),
                  _Stat(label: 'Trabalhadas', value: worked.asHoursMinutes),
                  _Stat(label: 'Extras', value: overtime.asHoursMinutes),
                  _Stat(label: 'Negativas', value: negative.asHoursMinutes),
                  _Stat(
                    label: 'Banco mês',
                    value: monthBank.asSignedHoursMinutes,
                  ),
                  _Stat(
                    label: 'Banco total',
                    value: totalBank.asSignedHoursMinutes,
                  ),
                  _Stat(label: 'Média diária', value: avg.asHoursMinutes),
                  _Stat(label: 'Maior jornada', value: maxW.asHoursMinutes),
                  _Stat(label: 'Menor jornada', value: minW.asHoursMinutes),
                  _Stat(label: 'Faltas', value: '$absences'),
                  _Stat(label: 'Folgas', value: '$dayOffs'),
                  _Stat(label: 'Feriados', value: '$holidays'),
                  _Stat(label: 'Atestados', value: '$medical'),
                ],
              ),
            ),
            const SizedBox(height: 16),
            AppReveal(
              index: 2,
              child: OutlinedTile(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Dashboard simples',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 12),
                    Text('Previsto × realizado'),
                    const SizedBox(height: 8),
                    _BarCompare(
                      expected: expected.inMinutes.toDouble(),
                      worked: worked.inMinutes.toDouble(),
                    ),
                    const SizedBox(height: 12),
                    Text('Evolução do banco no ano $year'),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 80,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (final e in annual.entries)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 2,
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Container(
                                      height: (e.value.inMinutes.abs() / 60)
                                          .clamp(4, 56)
                                          .toDouble(),
                                      decoration: BoxDecoration(
                                        color: e.value.isNegative
                                            ? colors.danger
                                            : AppColors.primary,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                    Text(
                                      e.key,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.labelSmall,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => export.sharePdf(
                days: monthDays,
                settings: settings,
                title: title,
                monthBank: monthBank,
                totalBank: totalBank,
              ),
              child: const Text('Exportar PDF'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => export.shareCsv(
                days: monthDays,
                settings: settings,
                title: title,
              ),
              child: const Text('Exportar CSV'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => context.push('/month-close'),
              child: const Text('Fechar mês'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 158,
      child: OutlinedTile(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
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
      ),
    );
  }
}

class _BarCompare extends StatelessWidget {
  const _BarCompare({required this.expected, required this.worked});

  final double expected;
  final double worked;

  @override
  Widget build(BuildContext context) {
    final max = (expected > worked ? expected : worked).clamp(
      1,
      double.infinity,
    );
    return Column(
      children: [
        _bar('Previsto', expected / max, AppColors.outline),
        const SizedBox(height: 6),
        _bar('Realizado', worked / max, AppColors.primary),
      ],
    );
  }

  Widget _bar(String label, double fraction, Color color) {
    return Row(
      children: [
        SizedBox(width: 72, child: Text(label)),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: fraction.clamp(0, 1),
              minHeight: 10,
              backgroundColor: AppColors.line,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}
