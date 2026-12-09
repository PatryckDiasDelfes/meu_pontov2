import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/domain/enums.dart';
import '../../core/domain/models.dart';
import '../../core/extensions/duration_format.dart';
import '../../core/providers/app_providers.dart';
import '../../motion/app_reveal.dart';
import '../../theme/app_chrome.dart';
import '../../theme/app_colors.dart';
import '../../ui/logo_bar.dart';
import '../../ui/outlined_tile.dart';

enum _HistoryFilter {
  all,
  complete,
  incomplete,
  positive,
  negative,
  absence,
  medical,
  dayOff,
  holiday,
}

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  late DateTime _month;
  _HistoryFilter _filter = _HistoryFilter.all;
  final _search = TextEditingController();
  late final _monthFormat = DateFormat('MMMM yyyy', 'pt_BR');
  late final _weekdayFormat = DateFormat('EEE', 'pt_BR');

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final allDays = ref.watch(workDaysProvider).valueOrNull ?? [];
    final settings =
        ref.watch(settingsProvider).valueOrNull ??
        UserSettings(schedules: UserSettings.defaultSchedules());
    final calc = ref.watch(calcProvider);
    final title = _monthFormat.format(_month);
    final balances = <WorkDay, DailyBalance>{};
    DailyBalance balanceFor(WorkDay day) =>
        balances.putIfAbsent(day, () => calc.dailyBalance(day, settings));
    var rows =
        allDays
            .where(
              (d) => d.date.year == _month.year && d.date.month == _month.month,
            )
            .toList()
          ..sort((a, b) => b.date.compareTo(a.date));

    final q = _search.text.trim().toLowerCase();
    if (q.isNotEmpty) {
      rows = rows
          .where((d) => (d.note ?? '').toLowerCase().contains(q))
          .toList();
    }

    rows = rows.where((d) {
      switch (_filter) {
        case _HistoryFilter.all:
          return true;
        case _HistoryFilter.complete:
          return d.phase == PunchPhase.completed;
        case _HistoryFilter.incomplete:
          return calc.isIncomplete(d);
        case _HistoryFilter.positive:
          return balanceFor(d).balance.inMinutes > 0;
        case _HistoryFilter.negative:
          return balanceFor(d).balance.isNegative;
        case _HistoryFilter.absence:
          return d.status == DayStatusKind.absence;
        case _HistoryFilter.medical:
          return d.status == DayStatusKind.medicalLeave;
        case _HistoryFilter.dayOff:
          return d.status == DayStatusKind.dayOff;
        case _HistoryFilter.holiday:
          return d.status == DayStatusKind.holiday;
      }
    }).toList();

    return ChromeScope(
      top: colors.background,
      bottom: colors.surface,
      child: Scaffold(
        appBar: LogoBar(
          title: 'Histórico',
          actions: [
            IconButton(
              tooltip: 'Início',
              icon: const Icon(Icons.home_outlined),
              onPressed: () => context.go('/home'),
            ),
          ],
        ),
        body: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              sliver: SliverList.list(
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
                              '${title[0].toUpperCase()}${title.substring(1)}',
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
                  TextField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      hintText: 'Buscar observação…',
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final f in _HistoryFilter.values)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: FilterChip(
                              label: Text(_filterLabel(f)),
                              selected: _filter == f,
                              onSelected: (_) => setState(() => _filter = f),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
              sliver: rows.isEmpty
                  ? SliverToBoxAdapter(
                      child: OutlinedTile(
                        child: Text(
                          'Nenhum registro encontrado neste mês.',
                          style: Theme.of(
                            context,
                          ).textTheme.bodyLarge?.copyWith(color: colors.muted),
                        ),
                      ),
                    )
                  : SliverList.builder(
                      itemCount: rows.length,
                      itemBuilder: (context, index) {
                        final day = rows[index];
                        final bal = balanceFor(day);
                        final weekday = _weekdayFormat.format(day.date);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: OutlinedTile(
                            onTap: () {
                              final iso = day.dateOnly
                                  .toIso8601String()
                                  .split('T')
                                  .first;
                              context.push('/day/$iso');
                            },
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${day.date.day.toString().padLeft(2, '0')} · $weekday',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleSmall,
                                      ),
                                    ),
                                    Text(
                                      bal.balance.asSignedHoursMinutes,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(
                                            color: bal.balance.isNegative
                                                ? colors.danger
                                                : colors.success,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${day.entryOf(TimeEntryType.clockIn)?.dateTime.asBrTime ?? '--:--'} → '
                                  '${day.entryOf(TimeEntryType.clockOut)?.dateTime.asBrTime ?? '--:--'}'
                                  ' · ${bal.worked.asHoursMinutes} / ${bal.expected.asHoursMinutes}',
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(color: colors.muted),
                                ),
                                if ((day.note ?? '').isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(day.note!),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  String _filterLabel(_HistoryFilter f) {
    switch (f) {
      case _HistoryFilter.all:
        return 'Todos';
      case _HistoryFilter.complete:
        return 'Completos';
      case _HistoryFilter.incomplete:
        return 'Incompletos';
      case _HistoryFilter.positive:
        return 'Saldo +';
      case _HistoryFilter.negative:
        return 'Saldo −';
      case _HistoryFilter.absence:
        return 'Faltas';
      case _HistoryFilter.medical:
        return 'Atestados';
      case _HistoryFilter.dayOff:
        return 'Folgas';
      case _HistoryFilter.holiday:
        return 'Feriados';
    }
  }
}
