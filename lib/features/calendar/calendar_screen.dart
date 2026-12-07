import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/domain/enums.dart';
import '../../core/domain/flexible_schedule_models.dart';
import '../../core/domain/models.dart';
import '../../core/extensions/duration_format.dart';
import '../../core/providers/app_providers.dart';
import '../../motion/app_pressable.dart';
import '../../motion/app_reveal.dart';
import '../../theme/app_chrome.dart';
import '../../theme/app_colors.dart';
import '../../ui/logo_bar.dart';
import '../../ui/outlined_tile.dart';

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  late DateTime _month;
  DateTime? _selected;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
    _selected = now.dateOnly;
  }

  void _shift(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
    });
  }


  Future<void> _editSelectedExpectation(UserSettings settings) async {
    final date = _selected;
    if (date == null) return;

    final db = await ref.read(databaseProvider.future);
    if (db.isMonthClosed(date.year, date.month)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('O mês está fechado. Reabra-o antes de alterar a programação.'),
        ),
      );
      return;
    }

    final current = settings.flexibleSchedule;
    final existing = current?.resolve(date);
    var kind = existing?.kind ?? ScheduledDayKind.work;
    final minutesController = TextEditingController(
      text: '${existing?.expectedMinutes ?? 480}',
    );

    final result = await showDialog<_DateScheduleEdit>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Programação de ${date.asBrDate}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<ScheduledDayKind>(
                initialValue: kind,
                decoration: const InputDecoration(labelText: 'Tipo de dia'),
                items: const [
                  DropdownMenuItem(
                    value: ScheduledDayKind.work,
                    child: Text('Jornada de trabalho'),
                  ),
                  DropdownMenuItem(
                    value: ScheduledDayKind.dayOff,
                    child: Text('Folga'),
                  ),
                  DropdownMenuItem(
                    value: ScheduledDayKind.unplanned,
                    child: Text('Sem expectativa'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) setDialogState(() => kind = value);
                },
              ),
              if (kind == ScheduledDayKind.work) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: minutesController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Carga esperada (minutos)',
                    helperText: 'Ex.: 440 minutos = 7h20',
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                final minutes = kind == ScheduledDayKind.work
                    ? int.tryParse(minutesController.text)
                    : 0;
                if (minutes == null || minutes < 0) return;
                Navigator.pop(
                  dialogContext,
                  _DateScheduleEdit(kind: kind, minutes: minutes),
                );
              },
              child: const Text('Salvar data'),
            ),
          ],
        ),
      ),
    );
    if (result == null || !mounted) return;

    FlexibleSchedule base;
    if (current != null) {
      base = current;
    } else {
      final legacy = settings.schedules.isEmpty
          ? UserSettings.defaultSchedules()
          : settings.schedules;
      base = FlexibleSchedule(
        mode: ScheduleMode.hybrid,
        weekdayRules: {
          for (final item in legacy)
            item.weekday: DaySchedule(
              kind: item.isWorkDay
                  ? ScheduledDayKind.work
                  : ScheduledDayKind.dayOff,
              expectedWorkMinutes:
                  item.isWorkDay ? item.expectedWork.inMinutes : 0,
            ),
        },
      );
    }

    final schedule = DaySchedule(
      kind: result.kind,
      expectedWorkMinutes: result.kind == ScheduledDayKind.work
          ? result.minutes
          : 0,
    );
    final updated = base.withDate(date, schedule);
    await ref
        .read(settingsProvider.notifier)
        .save(settings.copyWith(flexibleSchedule: updated));
    await db.addAudit(
      'schedule_date_override',
      detail: '${date.asBrDate}: ${result.kind.name}; ${result.minutes} min',
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Expectativa da data salva.')),
    );
  }

  Color _dayColor(WorkDay? day, DateTime date, UserSettings settings) {
    final today = DateTime.now().dateOnly;
    if (date.isAfter(today)) return AppColors.future;
    if (day == null) {
      final flexible = settings.flexibleSchedule;
      if (flexible != null) {
        final scheduled = flexible.resolve(date);
        if (scheduled == null ||
            scheduled.kind == ScheduledDayKind.unplanned) {
          return AppColors.future;
        }
        if (scheduled.kind == ScheduledDayKind.dayOff) return AppColors.info;
        return AppColors.future;
      }
      final schedule = settings.scheduleFor(date);
      if (!schedule.isWorkDay) return AppColors.info;
      return AppColors.future;
    }
    if (day.status.isExempt) return AppColors.info;
    if (day.status == DayStatusKind.absence) return AppColors.danger;
    final calc = ref.read(calcProvider);
    final bal = calc.dailyBalance(day, settings);
    if (bal.incomplete) return AppColors.danger;
    if (bal.balance.isNegative) return AppColors.warning;
    if (day.phase == PunchPhase.completed) return AppColors.success;
    return AppColors.primary;
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final days = ref.watch(workDaysProvider).valueOrNull ?? [];
    final settings =
        ref.watch(settingsProvider).valueOrNull ??
        UserSettings(schedules: UserSettings.defaultSchedules());
    final title = DateFormat('MMMM yyyy', 'pt_BR').format(_month);
    final first = DateTime(_month.year, _month.month, 1);
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final startWeekday = first.weekday; // 1=Mon
    final cells = <DateTime?>[];
    for (var i = 1; i < startWeekday; i++) {
      cells.add(null);
    }
    for (var d = 1; d <= daysInMonth; d++) {
      cells.add(DateTime(_month.year, _month.month, d));
    }

    WorkDay? findDay(DateTime date) {
      for (final d in days) {
        if (d.dateOnly == date) return d;
      }
      return null;
    }

    final selectedDay = _selected == null ? null : findDay(_selected!);
    final isCurrentMonth =
        _month.year == DateTime.now().year &&
        _month.month == DateTime.now().month;

    return ChromeScope(
      top: colors.background,
      bottom: colors.surface,
      child: Scaffold(
        appBar: LogoBar(
          title: 'Calendário',
          actions: [
            if (!isCurrentMonth)
              IconButton(
                tooltip: 'Ir para hoje',
                onPressed: () {
                  final now = DateTime.now();
                  setState(() {
                    _month = DateTime(now.year, now.month);
                    _selected = now.dateOnly;
                  });
                },
                icon: const Icon(Icons.today_outlined),
              ),
            IconButton(
              tooltip: 'Início',
              icon: const Icon(Icons.home_outlined),
              onPressed: () => context.go('/home'),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
          children: [
            AppReveal(
              index: 0,
              child: OutlinedTile(
                child: Column(
                  children: [
                    Row(
                      children: [
                        IconButton(
                          onPressed: () => _shift(-1),
                          icon: const Icon(Icons.chevron_left),
                        ),
                        Expanded(
                          child: AppPressable(
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: _selected ?? DateTime.now(),
                                firstDate: DateTime(2020),
                                lastDate: DateTime(2100),
                                locale: const Locale('pt', 'BR'),
                              );
                              if (picked != null) {
                                setState(() {
                                  _month = DateTime(picked.year, picked.month);
                                  _selected = picked.dateOnly;
                                });
                              }
                            },
                            child: Text(
                              '${title[0].toUpperCase()}${title.substring(1)}',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => _shift(1),
                          icon: const Icon(Icons.chevron_right),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: ['S', 'T', 'Q', 'Q', 'S', 'S', 'D']
                          .map(
                            (w) => Expanded(
                              child: Text(
                                w,
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.labelSmall
                                    ?.copyWith(color: colors.muted),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 8),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: cells.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 7,
                            mainAxisSpacing: 6,
                            crossAxisSpacing: 6,
                          ),
                      itemBuilder: (context, i) {
                        final date = cells[i];
                        if (date == null) return const SizedBox.shrink();
                        final day = findDay(date);
                        final selected = _selected == date;
                        final marker = _dayColor(day, date, settings);
                        return AppPressable(
                          onTap: () {
                            setState(() => _selected = date);
                          },
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: selected
                                  ? Border.all(
                                      color: AppColors.primary,
                                      width: 2,
                                    )
                                  : null,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  '${date.day}',
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(
                                        fontWeight: selected
                                            ? FontWeight.w800
                                            : FontWeight.w500,
                                      ),
                                ),
                                const SizedBox(height: 2),
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: marker,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            AppReveal(
              index: 1,
              child: Wrap(
                spacing: 10,
                runSpacing: 8,
                children: const [
                  _Legend(color: AppColors.success, label: 'Completo'),
                  _Legend(color: AppColors.danger, label: 'Incompleto'),
                  _Legend(color: AppColors.warning, label: 'Saldo −'),
                  _Legend(color: AppColors.info, label: 'Folga/feriado'),
                  _Legend(color: AppColors.future, label: 'Futuro'),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (_selected != null)
              AppReveal(
                index: 2,
                child: OutlinedTile(
                  onTap: () {
                    final iso = _selected!.toIso8601String().split('T').first;
                    context.push('/day/$iso');
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _selected!.asBrDate,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      if (selectedDay == null) ...[
                        Text(
                          'Sem registros neste dia.',
                          style: Theme.of(
                            context,
                          ).textTheme.bodyMedium?.copyWith(color: colors.muted),
                        ),
                        if (settings.flexibleSchedule != null)
                          Builder(builder: (context) {
                            final scheduled = settings.flexibleSchedule!.resolve(_selected!);
                            final label = scheduled == null || scheduled.kind == ScheduledDayKind.unplanned
                                ? 'Sem programação definida'
                                : scheduled.kind == ScheduledDayKind.dayOff
                                    ? 'Folga programada'
                                    : scheduled.expectedMinutes == null
                                        ? 'Jornada prevista sem duração definida'
                                        : 'Jornada prevista: ${Duration(minutes: scheduled.expectedMinutes!).asHoursMinutes}';
                            return Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.muted)),
                            );
                          }),
                      ]
                      else ...[
                        Text(
                          'Entrada ${selectedDay.entryOf(TimeEntryType.clockIn)?.dateTime.asBrTime ?? '--:--'} · '
                          'Saída ${selectedDay.entryOf(TimeEntryType.clockOut)?.dateTime.asBrTime ?? '--:--'}',
                        ),
                        const SizedBox(height: 4),
                        Text(
                          selectedDay.status.labelPt,
                          style: TextStyle(color: colors.muted),
                        ),
                      ],
                      if (settings.flexibleSchedule != null) ...[
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () => _editSelectedExpectation(settings),
                            icon: const Icon(Icons.edit_calendar_outlined),
                            label: const Text('Definir expectativa desta data'),
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Text(
                        'Toque para ver detalhes',
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              color: AppColors.primaryDark,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}


class _DateScheduleEdit {
  const _DateScheduleEdit({required this.kind, required this.minutes});
  final ScheduledDayKind kind;
  final int minutes;
}
