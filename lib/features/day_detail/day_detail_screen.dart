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
import '../../ui/meu_ponto_app_bar.dart';
import '../../ui/outlined_tile.dart';
import '../../ui/status_chip.dart';

class DayDetailScreen extends ConsumerStatefulWidget {
  const DayDetailScreen({super.key, required this.dateIso});

  final String dateIso;

  @override
  ConsumerState<DayDetailScreen> createState() => _DayDetailScreenState();
}

class _DayDetailScreenState extends ConsumerState<DayDetailScreen> {
  final _note = TextEditingController();
  WorkDay? _day;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final date = DateTime.parse(widget.dateIso);
    final day = await ref.read(workDaysProvider.notifier).ensureDate(date);
    if (!mounted) return;
    setState(() {
      _day = day;
      _note.text = day.note ?? '';
    });
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final settings =
        ref.watch(settingsProvider).valueOrNull ??
        UserSettings(schedules: UserSettings.defaultSchedules());
    final calc = ref.watch(calcProvider);
    final day = _day;
    final date = DateTime.parse(widget.dateIso);
    final title = DateFormat("EEEE, d 'de' MMMM", 'pt_BR').format(date);

    return ChromeScope(
      top: colors.background,
      bottom: colors.background,
      child: Scaffold(
        appBar: meuPontoAppBar(
          context,
          title: 'Detalhe do dia',
          actions: [
            TextButton(
              onPressed: () => context.push('/manual-edit/${widget.dateIso}'),
              child: const Text('Editar'),
            ),
          ],
        ),
        body: day == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  AppReveal(
                    index: 0,
                    child: Text(
                      '${title[0].toUpperCase()}${title.substring(1)}',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  const SizedBox(height: 12),
                  AppReveal(index: 1, child: StatusChip(status: day.status)),
                  const SizedBox(height: 16),
                  AppReveal(
                    index: 2,
                    child: OutlinedTile(
                      child: Column(
                        children: [
                          for (final t in TimeEntryType.values)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                children: [
                                  Expanded(child: Text(t.labelPt)),
                                  Text(
                                    day.entryOf(t)?.dateTime.asBrTime ??
                                        '--:--',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Builder(
                    builder: (context) {
                      final bal = calc.dailyBalance(day, settings);
                      return AppReveal(
                        index: 3,
                        child: OutlinedTile(
                          child: Column(
                            children: [
                              _kv('Trabalhado', bal.worked.asHoursMinutes),
                              _kv('Previsto', bal.expected.asHoursMinutes),
                              _kv('Saldo', bal.balance.asSignedHoursMinutes),
                              _kv(
                                'Banco acumulado',
                                ref
                                    .watch(bankTotalProvider)
                                    .asSignedHoursMinutes,
                              ),
                              if (bal.incomplete)
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Text(
                                    'Registro incompleto neste dia.',
                                    style: TextStyle(color: colors.danger),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Status do dia',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final s in DayStatusKind.values)
                        ChoiceChip(
                          label: Text(s.labelPt),
                          selected: day.status == s,
                          onSelected: (_) async {
                            await ref
                                .read(workDaysProvider.notifier)
                                .updateDayMeta(dayId: day.id, status: s);
                            await _load();
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Observação',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _note,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      hintText: 'Consulta, hora extra, treinamento…',
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () async {
                      await ref
                          .read(workDaysProvider.notifier)
                          .updateDayMeta(
                            dayId: day.id,
                            note: _note.text.trim(),
                            clearNote: _note.text.trim().isEmpty,
                          );
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Observação salva.')),
                      );
                      await _load();
                    },
                    child: const Text('Salvar observação'),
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
