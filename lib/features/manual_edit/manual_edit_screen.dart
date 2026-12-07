import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../ui/meu_ponto_app_bar.dart';

import '../../core/domain/enums.dart';
import '../../core/domain/models.dart';
import '../../core/extensions/duration_format.dart';
import '../../core/providers/app_providers.dart';
import '../../motion/app_reveal.dart';
import '../../theme/app_chrome.dart';
import '../../theme/app_colors.dart';
import '../../ui/outlined_tile.dart';

class ManualEditScreen extends ConsumerStatefulWidget {
  const ManualEditScreen({super.key, required this.dateIso});

  final String dateIso;

  @override
  ConsumerState<ManualEditScreen> createState() => _ManualEditScreenState();
}

class _ManualEditScreenState extends ConsumerState<ManualEditScreen> {
  WorkDay? _day;
  final _times = <TimeEntryType, TimeOfDay?>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final date = DateTime.parse(widget.dateIso);
    final today = DateTime.now().dateOnly;
    if (date.isAfter(today)) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Data futura'),
          content: const Text(
            'Você está editando um dia futuro. Deseja continuar?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Continuar'),
            ),
          ],
        ),
      );
      if (ok != true) {
        if (mounted) context.pop();
        return;
      }
    }
    final day = await ref.read(workDaysProvider.notifier).ensureDate(date);
    if (!mounted) return;
    setState(() {
      _day = day;
      for (final t in TimeEntryType.values) {
        final e = day.entryOf(t);
        _times[t] = e == null
            ? null
            : TimeOfDay(hour: e.dateTime.hour, minute: e.dateTime.minute);
      }
    });
  }

  Future<void> _pick(TimeEntryType type) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _times[type] ?? TimeOfDay.now(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _times[type] = picked);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final day = _day;

    return ChromeScope(
      top: colors.background,
      bottom: colors.background,
      child: Scaffold(
        appBar: meuPontoAppBar(context, title: 'Editar horários'),
        body: day == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  AppReveal(
                    index: 0,
                    child: Text(
                      day.date.asBrDate,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  const SizedBox(height: 16),
                  for (var i = 0; i < TimeEntryType.values.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: AppReveal(
                        index: i + 1,
                        child: OutlinedTile(
                          onTap: () => _pick(TimeEntryType.values[i]),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(TimeEntryType.values[i].labelPt),
                              ),
                              Text(
                                _times[TimeEntryType.values[i]] == null
                                    ? '--:--'
                                    : '${_times[TimeEntryType.values[i]]!.hour.toString().padLeft(2, '0')}:${_times[TimeEntryType.values[i]]!.minute.toString().padLeft(2, '0')}',
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              if (_times[TimeEntryType.values[i]] != null)
                                IconButton(
                                  icon: const Icon(Icons.clear),
                                  onPressed: () async {
                                    final type = TimeEntryType.values[i];
                                    final removed = await ref
                                        .read(workDaysProvider.notifier)
                                        .deleteEntry(dayId: day.id, type: type);
                                    setState(() => _times[type] = null);
                                    if (!context.mounted || removed == null) {
                                      return;
                                    }
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          '${type.labelPt} excluído',
                                        ),
                                        action: SnackBarAction(
                                          label: 'Desfazer',
                                          onPressed: () {
                                            ref
                                                .read(workDaysProvider.notifier)
                                                .restoreEntry(day, removed);
                                            _load();
                                          },
                                        ),
                                      ),
                                    );
                                  },
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: () async {
                      for (final t in TimeEntryType.values) {
                        final tod = _times[t];
                        if (tod == null) continue;
                        final dt = DateTime(
                          day.date.year,
                          day.date.month,
                          day.date.day,
                          tod.hour,
                          tod.minute,
                        );
                        final error = await ref
                            .read(workDaysProvider.notifier)
                            .updateEntryTime(
                              dayId: day.id,
                              type: t,
                              newTime: dt,
                            );
                        if (error != null && context.mounted) {
                          ScaffoldMessenger.of(
                            context,
                          ).showSnackBar(SnackBar(content: Text(error)));
                          return;
                        }
                      }
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Horários salvos.')),
                      );
                      context.pop();
                    },
                    child: const Text('Salvar'),
                  ),
                  const SizedBox(height: 20),
                  AppReveal(index: 6, child: _EditHistoryBlock(day: day)),
                ],
              ),
      ),
    );
  }
}

class _EditHistoryBlock extends ConsumerWidget {
  const _EditHistoryBlock({required this.day});

  final WorkDay day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final db = ref.watch(databaseProvider).valueOrNull;
    final entryIds = day.entries.map((e) => e.id).toSet();
    final edits =
        (db?.readEdits() ?? [])
            .where((e) => entryIds.contains(e.entryId))
            .toList()
          ..sort((a, b) => b.changedAt.compareTo(a.changedAt));

    return OutlinedTile(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Histórico de ajustes',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          if (edits.isEmpty)
            Text(
              'Nenhuma alteração manual neste dia ainda.',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: colors.muted),
            )
          else
            for (final edit in edits.take(12))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _fieldLabel(edit.field),
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${_shortTime(edit.oldValue)} → ${_shortTime(edit.newValue)}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    Text(
                      edit.changedAt.asBrDateTime,
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: colors.muted),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  String _fieldLabel(String field) {
    for (final t in TimeEntryType.values) {
      if (t.name == field) return t.labelPt;
    }
    return field;
  }

  String _shortTime(String iso) {
    try {
      return DateTime.parse(iso).asBrTime;
    } catch (_) {
      return iso;
    }
  }
}
