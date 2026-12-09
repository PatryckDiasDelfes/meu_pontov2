import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/domain/enums.dart';
import '../../core/domain/models.dart';
import '../../core/extensions/duration_format.dart';
import '../../core/providers/app_providers.dart';
import '../../motion/app_count_up.dart';
import '../../motion/app_motion.dart';
import '../../motion/app_pressable.dart';
import '../../motion/app_progress.dart';
import '../../motion/app_reveal.dart';
import '../../motion/app_success.dart';
import '../../theme/app_chrome.dart';
import '../../theme/app_colors.dart';
import '../../ui/logo_bar.dart';
import '../../ui/outlined_tile.dart';
import '../../ui/status_chip.dart';
import 'quick_punch.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  Timer? _clock;
  DateTime _now = DateTime.now();
  DateTime? _overnightUntil;
  late final _seconds = ValueNotifier(_now);
  late final _weekdayFormat = DateFormat('EEEE', 'pt_BR');
  late final _dateFormat = DateFormat("d 'de' MMMM", 'pt_BR');

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (TickerMode.valuesOf(context).enabled) {
      if (_clock != null) return;
      _now = DateTime.now();
      _seconds.value = _now;
      _clock = Timer.periodic(const Duration(seconds: 1), (_) {
        final now = DateTime.now();
        _seconds.value = now;
        final cutoff = _overnightUntil;
        if (now.dateOnly != _now.dateOnly ||
            now.hour != _now.hour ||
            now.minute != _now.minute ||
            (cutoff != null &&
                _now.isBefore(cutoff) &&
                !now.isBefore(cutoff))) {
          setState(() => _now = now);
        }
      });
    } else {
      _clock?.cancel();
      _clock = null;
    }
  }

  @override
  void dispose() {
    _clock?.cancel();
    _seconds.dispose();
    super.dispose();
  }

  String _greeting() {
    final h = _now.hour;
    if (h < 12) return 'Bom dia';
    if (h < 18) return 'Boa tarde';
    return 'Boa noite';
  }

  String _statusLabel(WorkDay day) {
    if (day.status.isExempt) return day.status.labelPt.toUpperCase();
    switch (day.phase) {
      case PunchPhase.needClockIn:
        return 'AGUARDANDO ENTRADA';
      case PunchPhase.needBreakStart:
        return 'EM EXPEDIENTE';
      case PunchPhase.needBreakEnd:
        return 'EM INTERVALO';
      case PunchPhase.needClockOut:
        return 'EM EXPEDIENTE';
      case PunchPhase.completed:
        return 'EXPEDIENTE FINALIZADO';
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final settings = ref.watch(settingsProvider).valueOrNull;
    final db = ref.watch(databaseProvider).valueOrNull;
    final dayAsync = ref.watch(workDaysProvider).whenData((_) {
      if (db == null) return null;
      return punchDayFor(
        db.dayByDate,
        _now,
        allowOvernight: settings?.allowOvernight ?? false,
      );
    });
    final activeDay = dayAsync.valueOrNull;
    _overnightUntil = activeDay?.dateOnly == _now.dateOnly
        ? null
        : activeDay
              ?.entryOf(TimeEntryType.clockIn)
              ?.dateTime
              .add(const Duration(days: 1));
    final bank = ref.watch(bankTotalProvider);
    final calc = ref.watch(calcProvider);
    final name = settings?.displayName.trim().isNotEmpty == true
        ? settings!.displayName.trim()
        : 'Você';
    final weekday = _weekdayFormat.format(_now);
    final dateLine = _dateFormat.format(_now);

    return ChromeScope(
      top: colors.background,
      bottom: colors.surface,
      child: Scaffold(
        appBar: const LogoBar(),
        body: dayAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Erro: $e')),
          data: (day) {
            final workDay =
                day ??
                WorkDay(
                  id: 'temp',
                  date: _now.dateOnly,
                  status: DayStatusKind.normal,
                );
            final userSettings =
                settings ??
                UserSettings(schedules: UserSettings.defaultSchedules());
            final balance = calc.dailyBalance(workDay, userSettings);
            final progress = balance.expected.inMinutes == 0
                ? 0.0
                : (balance.worked.inMinutes / balance.expected.inMinutes).clamp(
                    0.0,
                    1.0,
                  );
            final completed = workDay.phase == PunchPhase.completed;

            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
              children: [
                AppReveal(
                  index: 0,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_greeting()}, $name.',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${weekday[0].toUpperCase()}${weekday.substring(1)}, $dateLine',
                        style: Theme.of(
                          context,
                        ).textTheme.bodyMedium?.copyWith(color: colors.muted),
                      ),
                      const SizedBox(height: 4),
                      ValueListenableBuilder(
                        valueListenable: _seconds,
                        builder: (context, now, _) => Text(
                          now.asBrClockTime,
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                color: AppColors.primaryDark,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                AppReveal(
                  index: 1,
                  child: OutlinedTile(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              workDay.dateOnly == _now.dateOnly
                                  ? 'HOJE'
                                  : 'JORNADA DE ${workDay.date.asBrDate}',
                              style: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                  ),
                            ),
                            const Spacer(),
                            StatusChip(
                              status: workDay.status,
                              label: _statusLabel(workDay),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Center(
                          child: AppProgressRing(
                            value: progress,
                            size: 120,
                            color: completed
                                ? colors.success
                                : AppColors.primary,
                            track: colors.line,
                            child: completed
                                ? AppSuccess(color: colors.success, size: 40)
                                : Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      AppCountUp(
                                        value: balance.worked.inMinutes
                                            .toDouble(),
                                        format: (v) => Duration(
                                          minutes: v.round(),
                                        ).asHoursMinutes,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w800,
                                            ),
                                      ),
                                      Text(
                                        balance.hasExpectation
                                            ? 'de ${balance.expected.asHoursMinutes}'
                                            : 'sem jornada prevista',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(color: colors.muted),
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        _Timeline(day: workDay),
                        const SizedBox(height: 12),
                        _MetricRow(
                          items: [
                            ('Trabalhado', balance.worked.asHoursMinutes),
                            ('Intervalo', balance.breakDuration.asHoursMinutes),
                            (
                              'Saldo',
                              balance.hasExpectation
                                  ? balance.balance.asSignedHoursMinutes
                                  : '—',
                            ),
                          ],
                        ),
                        if (balance.expectedExit != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            'Saída prevista: ${balance.expectedExit!.asBrTime}',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: AppColors.primaryDark,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ],
                        if (workDay.phase == PunchPhase.needBreakEnd) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Intervalo iniciado há ${balance.breakDuration.asHoursMinutes}.',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: colors.warning),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                AppPressable(
                  onTap: completed
                      ? () {}
                      : () => registerQuickPunch(context, ref, workDay),
                  child: AnimatedContainer(
                    duration: AppMotion.md,
                    height: 56,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: completed ? colors.success : AppColors.primary,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      completed
                          ? 'EXPEDIENTE FINALIZADO'
                          : workDay.phase.buttonLabel.toUpperCase(),
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                ),
                if (workDay.phase == PunchPhase.needBreakStart)
                  OutlinedButton(
                    onPressed: () => registerQuickPunch(
                      context,
                      ref,
                      workDay,
                      requestedType: TimeEntryType.clockOut,
                    ),
                    child: const Text('Registrar saída sem intervalo'),
                  ),
                if (workDay.phase == PunchPhase.needClockOut)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: OutlinedButton.icon(
                      onPressed: () => registerQuickPunch(
                        context,
                        ref,
                        workDay,
                        requestedType: TimeEntryType.breakStart,
                      ),
                      icon: const Icon(Icons.free_breakfast_outlined),
                      label: const Text('Registrar outro intervalo'),
                    ),
                  ),
                if (!completed)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Um toque registra o próximo ponto. Você pode desfazer no aviso.',
                      textAlign: TextAlign.center,
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: colors.muted),
                    ),
                  ),
                const SizedBox(height: 16),
                AppReveal(
                  index: 3,
                  child: OutlinedTile(
                    onTap: () => context.push('/time-bank'),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Banco de horas',
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                "Hoje ${balance.hasExpectation ? balance.balance.asSignedHoursMinutes : 'sem apuração'} · Total ${bank.asSignedHoursMinutes}",
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: colors.muted),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right, color: colors.muted),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                AppReveal(
                  index: 4,
                  child: OutlinedTile(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Quanto posso sair?',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 12),
                        _ExitHints(
                          day: workDay,
                          settings: userSettings,
                          bank: bank,
                          balance: balance,
                          now: _now,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                AppReveal(
                  index: 5,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _ShortcutChip(
                        label: 'Calendário',
                        onTap: () => context.go('/calendar'),
                      ),
                      _ShortcutChip(
                        label: 'Simular saída',
                        onTap: () => context.push('/simulator'),
                      ),
                      _ShortcutChip(
                        label: 'Relatório',
                        onTap: () => context.push('/reports'),
                      ),
                      _ShortcutChip(
                        label: 'Editar horários',
                        onTap: () => context.push(
                          '/manual-edit/${workDay.dateOnly.toIso8601String().split('T').first}',
                        ),
                      ),
                      _ShortcutChip(
                        label: 'Observação',
                        onTap: () => context.push(
                          '/day/${workDay.dateOnly.toIso8601String().split('T').first}',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Timeline extends StatelessWidget {
  const _Timeline({required this.day});

  final WorkDay day;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final entries = day.chronologicalEntries;
    String label(TimeEntryType type) {
      switch (type) {
        case TimeEntryType.clockIn:
          return 'Entrada';
        case TimeEntryType.breakStart:
          return 'Saída para intervalo';
        case TimeEntryType.breakEnd:
          return 'Retorno do intervalo';
        case TimeEntryType.clockOut:
          return 'Saída';
      }
    }

    return Column(
      children: [
        if (entries.isEmpty)
          Text(
            'Nenhum registro realizado.',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: colors.muted),
          ),
        for (var i = 0; i < entries.length; i++) ...[
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label(entries[i].type),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              Text(
                entries[i].dateTime.asBrTime,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (entries[i].edited)
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Icon(Icons.edit, size: 14, color: colors.muted),
                ),
            ],
          ),
          if (i < entries.length - 1)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(width: 2, height: 14, color: colors.line),
              ),
            ),
        ],
      ],
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({required this.items});

  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Row(
      children: [
        for (final item in items)
          Expanded(
            child: Column(
              children: [
                Text(
                  item.$2,
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  item.$1,
                  style: Theme.of(
                    context,
                  ).textTheme.labelSmall?.copyWith(color: colors.muted),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ExitHints extends ConsumerWidget {
  const _ExitHints({
    required this.day,
    required this.settings,
    required this.bank,
    required this.balance,
    required this.now,
  });

  final WorkDay day;
  final UserSettings settings;
  final Duration bank;
  final DailyBalance balance;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final calc = ref.watch(calcProvider);
    final colors = AppColors.of(context);
    final normal = balance.expectedExit;
    final ifNow = calc.simulateExit(day, settings, now);
    DateTime? zeroBank;
    if (day.entryOf(TimeEntryType.clockIn) != null &&
        day.phase != PunchPhase.completed &&
        balance.hasExpectation) {
      final expected = balance.expected;
      final needed = expected - bank;
      final clockIn = day.entryOf(TimeEntryType.clockIn)!.dateTime;
      final br = calc.expectedBreakFor(day, settings);
      final breakTaken = day.entryOf(TimeEntryType.breakEnd) != null
          ? balance.breakDuration
          : br;
      final workNeeded = needed.isNegative ? expected : needed;
      zeroBank = clockIn
          .add(workNeeded < Duration.zero ? expected : workNeeded)
          .add(breakTaken);
    }

    Widget row(String label, String value, {Color? valueColor}) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            Expanded(
              child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
            ),
            Text(
              value,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: valueColor ?? colors.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        row('Saída normal', normal?.asBrTime ?? '--:--'),
        row('Zerar banco', zeroBank?.asBrTime ?? '--:--'),
        row(
          'Se sair agora',
          ifNow.hasExpectation
              ? ifNow.balance.asSignedHoursMinutes
              : 'Sem expectativa',
          valueColor: ifNow.balance.isNegative ? colors.danger : colors.success,
        ),
      ],
    );
  }
}

class _ShortcutChip extends StatelessWidget {
  const _ShortcutChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppPressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.of(context).line),
          color: AppColors.of(context).surface,
        ),
        child: Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
