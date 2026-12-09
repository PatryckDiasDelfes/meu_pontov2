import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/domain/flexible_schedule_models.dart';
import '../../core/domain/models.dart';
import '../../core/extensions/duration_format.dart';
import '../../core/providers/app_providers.dart';
import '../../motion/app_reveal.dart';
import '../../theme/app_chrome.dart';
import '../../theme/app_colors.dart';
import '../../ui/meu_ponto_app_bar.dart';
import '../../ui/outlined_tile.dart';

class ScheduleSettingsScreen extends ConsumerStatefulWidget {
  const ScheduleSettingsScreen({super.key});

  @override
  ConsumerState<ScheduleSettingsScreen> createState() =>
      _ScheduleSettingsScreenState();
}

class _ScheduleSettingsScreenState
    extends ConsumerState<ScheduleSettingsScreen> {
  late ScheduleMode _mode;
  late Map<int, DaySchedule> _rules;
  FlexibleSchedule? _original;
  ContractLoad? _contractLoad;
  ScheduleCycle? _cycle;
  SchedulePreset? _preset;
  late DateTime _cycleAnchor;
  late int _cycleWorkMinutes;

  static const _labels = {
    DateTime.monday: 'Segunda-feira',
    DateTime.tuesday: 'Terça-feira',
    DateTime.wednesday: 'Quarta-feira',
    DateTime.thursday: 'Quinta-feira',
    DateTime.friday: 'Sexta-feira',
    DateTime.saturday: 'Sábado',
    DateTime.sunday: 'Domingo',
  };

  @override
  void initState() {
    super.initState();
    final settings = ref.read(settingsProvider).valueOrNull ??
        UserSettings(schedules: UserSettings.defaultSchedules());
    _original = settings.flexibleSchedule;
    _contractLoad = _original?.contractLoad;
    _cycle = _original?.cycle;
    _cycleAnchor = _cycle?.anchorDate ?? DateTime.now().dateOnly;
    _cycleWorkMinutes = _cycle?.pattern.first.expectedMinutes ?? 480;
    _preset = _guessPreset(_cycle);
    _mode = _original?.mode ?? ScheduleMode.planned;
    if (_original != null) {
      _rules = Map<int, DaySchedule>.from(_original!.weekdayRules);
    } else {
      final legacy = settings.schedules.isEmpty
          ? UserSettings.defaultSchedules()
          : settings.schedules;
      _rules = {
        for (final item in legacy)
          item.weekday: DaySchedule(
            kind: item.isWorkDay
                ? ScheduledDayKind.work
                : ScheduledDayKind.dayOff,
            expectedWorkMinutes:
                item.isWorkDay ? item.expectedWork.inMinutes : 0,
          ),
      };
    }
  }

  DaySchedule _ruleFor(int weekday) =>
      _rules[weekday] ??
      const DaySchedule(kind: ScheduledDayKind.unplanned);

  Future<void> _editExpectedMinutes(int weekday) async {
    final current = _ruleFor(weekday);
    final controller = TextEditingController(
      text: '${current.expectedMinutes ?? 480}',
    );
    final minutes = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Jornada de ${_labels[weekday]}'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Duração esperada em minutos',
            helperText: 'Ex.: 480 = 8 horas; 440 = 7h20',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, int.tryParse(controller.text)),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    if (minutes == null || minutes < 0) return;
    setState(() {
      _rules[weekday] = DaySchedule(
        kind: ScheduledDayKind.work,
        expectedWorkMinutes: minutes,
        periods: current.periods,
      );
    });
  }

  void _setKind(int weekday, ScheduledDayKind kind) {
    final current = _ruleFor(weekday);
    setState(() {
      _rules[weekday] = DaySchedule(
        kind: kind,
        periods: kind == ScheduledDayKind.work ? current.periods : const [],
        expectedWorkMinutes: kind == ScheduledDayKind.work
            ? (current.expectedMinutes ?? 480)
            : 0,
      );
    });
  }



  SchedulePreset? _guessPreset(ScheduleCycle? cycle) {
    if (cycle == null) return null;
    bool matches(int workDays, int restDays, {int? minutes}) {
      if (cycle.cycleDays != workDays + restDays) return false;
      for (var i = 0; i < cycle.cycleDays; i++) {
        final expectedKind = i < workDays
            ? ScheduledDayKind.work
            : ScheduledDayKind.dayOff;
        if (cycle.pattern[i].kind != expectedKind) return false;
        if (i < workDays &&
            minutes != null &&
            cycle.pattern[i].expectedMinutes != minutes) return false;
      }
      return true;
    }

    if (matches(5, 2)) return SchedulePreset.fiveByTwo;
    if (matches(6, 1)) return SchedulePreset.sixByOne;
    if (matches(4, 3)) return SchedulePreset.fourByThree;
    if (matches(1, 1, minutes: 720)) {
      return SchedulePreset.twelveByThirtySix;
    }
    return null;
  }

  void _applyPreset(SchedulePreset? preset) {
    setState(() {
      _preset = preset;
      if (preset == SchedulePreset.twelveByThirtySix) {
        _cycleWorkMinutes = 720;
      } else if (preset != null) {
        _cycleWorkMinutes = 480;
      }
      _cycle = preset == null
          ? null
          : ScheduleCycle.fromPreset(
              anchorDate: _cycleAnchor,
              preset: preset,
              workMinutes: _cycleWorkMinutes,
            );
    });
  }

  Future<void> _pickCycleAnchor() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _cycleAnchor,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _cycleAnchor = picked.dateOnly;
      if (_preset != null) {
        _cycle = ScheduleCycle.fromPreset(
          anchorDate: _cycleAnchor,
          preset: _preset!,
          workMinutes: _cycleWorkMinutes,
        );
      }
    });
  }

  Future<void> _editCycleWorkMinutes() async {
    final controller = TextEditingController(text: '$_cycleWorkMinutes');
    final minutes = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Duração dos dias de trabalho'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Minutos por dia de trabalho',
            helperText: 'Ex.: 480 = 8h; 720 = 12h',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, int.tryParse(controller.text)),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    if (minutes == null || minutes <= 0) {
      return;
    }
    setState(() {
      _cycleWorkMinutes = minutes;
      if (_preset != null) {
        _cycle = ScheduleCycle.fromPreset(
          anchorDate: _cycleAnchor,
          preset: _preset!,
          workMinutes: minutes,
        );
      }
    });
  }

  Future<void> _editContractLoad() async {
    final current = _contractLoad;
    var kind = current?.kind ?? ContractLoadKind.weekly;
    final minutesController = TextEditingController(
      text: '${current?.minutes ?? 2640}',
    );
    final cycleController = TextEditingController(
      text: '${current?.cycleDays ?? 14}',
    );
    final result = await showDialog<ContractLoad>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Carga horária contratual'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<ContractLoadKind>(
                initialValue: kind,
                decoration: const InputDecoration(labelText: 'Referência'),
                items: const [
                  DropdownMenuItem(value: ContractLoadKind.perDate, child: Text('Por jornada/data')),
                  DropdownMenuItem(value: ContractLoadKind.weekly, child: Text('Total semanal')),
                  DropdownMenuItem(value: ContractLoadKind.monthly, child: Text('Total mensal')),
                  DropdownMenuItem(value: ContractLoadKind.cycle, child: Text('Total por ciclo')),
                ],
                onChanged: (value) {
                  if (value != null) setDialogState(() => kind = value);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: minutesController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Carga total em minutos',
                  helperText: 'Ex.: 2640 minutos = 44 horas',
                ),
              ),
              if (kind == ContractLoadKind.cycle) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: cycleController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Duração do ciclo em dias',
                    helperText: 'Ex.: 14, 21 ou 28',
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                final minutes = int.tryParse(minutesController.text);
                final cycleDays = kind == ContractLoadKind.cycle
                    ? int.tryParse(cycleController.text)
                    : null;
                if (minutes == null || minutes <= 0 ||
                    (kind == ContractLoadKind.cycle &&
                        (cycleDays == null || cycleDays <= 0))) {
                  return;
                }
                Navigator.pop(
                  dialogContext,
                  ContractLoad(
                    kind: kind,
                    minutes: minutes,
                    cycleDays: cycleDays,
                    effectiveFrom: current?.effectiveFrom,
                  ),
                );
              },
              child: const Text('Salvar carga'),
            ),
          ],
        ),
      ),
    );
    if (result != null) setState(() => _contractLoad = result);
  }

  Future<void> _save(UserSettings settings) async {
    final flexible = FlexibleSchedule(
      mode: _mode,
      weekdayRules: _rules,
      cycle: _cycle,
      contractLoad: _contractLoad,
      dateOverrides: [
        for (final entry in (_original?.dateOverrides ?? {}).entries)
          DateSchedule(
            date: DateTime.parse(entry.key),
            schedule: entry.value,
          ),
      ],
    );
    await ref
        .read(settingsProvider.notifier)
        .save(settings.copyWith(flexibleSchedule: flexible));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Programação flexível salva.')),
    );
    setState(() => _original = flexible);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final settings = ref.watch(settingsProvider).valueOrNull ??
        UserSettings(schedules: UserSettings.defaultSchedules());

    return ChromeScope(
      top: colors.background,
      bottom: colors.background,
      child: Scaffold(
        appBar: meuPontoAppBar(context, title: 'Programação de jornada'),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            AppReveal(
              index: 0,
              child: OutlinedTile(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Como você organiza sua jornada?',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<ScheduleMode>(
                      initialValue: _mode,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Modelo de programação',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: ScheduleMode.planned,
                          child: Text('Escala antecipada'),
                        ),
                        DropdownMenuItem(
                          value: ScheduleMode.onDemand,
                          child: Text('Jornada sob demanda'),
                        ),
                        DropdownMenuItem(
                          value: ScheduleMode.hybrid,
                          child: Text('Modelo híbrido'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value != null) setState(() => _mode = value);
                      },
                    ),
                    const SizedBox(height: 10),
                    Text(
                      switch (_mode) {
                        ScheduleMode.planned =>
                          'Use regras recorrentes para programar seus dias e folgas. Exceções por data são preservadas.',
                        ScheduleMode.onDemand =>
                          'Nenhuma jornada é presumida. Registre o ponto e informe a expectativa depois, se desejar apurar a diferença.',
                        ScheduleMode.hybrid =>
                          'Combine regras recorrentes com ajustes individuais em datas específicas.',
                      },
                      style: Theme.of(context)
                          .textTheme.bodySmall
                          ?.copyWith(color: colors.muted),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (_mode != ScheduleMode.onDemand) ...[
              Text('Regras semanais',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              for (var weekday = DateTime.monday;
                  weekday <= DateTime.sunday;
                  weekday++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppReveal(
                    index: weekday,
                    child: OutlinedTile(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _labels[weekday]!,
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                              ),
                              DropdownButton<ScheduledDayKind>(
                                value: _ruleFor(weekday).kind,
                                items: const [
                                  DropdownMenuItem(
                                    value: ScheduledDayKind.work,
                                    child: Text('Trabalho'),
                                  ),
                                  DropdownMenuItem(
                                    value: ScheduledDayKind.dayOff,
                                    child: Text('Folga'),
                                  ),
                                  DropdownMenuItem(
                                    value: ScheduledDayKind.unplanned,
                                    child: Text('Não definido'),
                                  ),
                                ],
                                onChanged: (value) {
                                  if (value != null) _setKind(weekday, value);
                                },
                              ),
                            ],
                          ),
                          if (_ruleFor(weekday).kind ==
                              ScheduledDayKind.work)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                onPressed: () =>
                                    _editExpectedMinutes(weekday),
                                icon: const Icon(Icons.schedule),
                                label: Text(
                                  'Carga: ${_ruleFor(weekday).expectedMinutes == null ? 'não definida' : Duration(minutes: _ruleFor(weekday).expectedMinutes!).asHoursMinutes}',
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
            ] else
              OutlinedTile(
                child: Text(
                  'As regras semanais ficam preservadas, mas não serão usadas enquanto o modo sob demanda estiver ativo.',
                  style: Theme.of(context)
                      .textTheme.bodySmall
                      ?.copyWith(color: colors.muted),
                ),
              ),


            if (_mode != ScheduleMode.onDemand) ...[
              const SizedBox(height: 16),
              OutlinedTile(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Modelo de escala por ciclo',
                        style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 8),
                    if (_cycle != null && _preset == null) ...[
                      const Text('Ciclo personalizado preservado.'),
                      TextButton(
                        onPressed: () => setState(() => _cycle = null),
                        child: const Text('Remover ciclo personalizado'),
                      ),
                    ] else
                      DropdownButtonFormField<SchedulePreset?>(
                        initialValue: _preset,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Atalho de escala',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem<SchedulePreset?>(value: null, child: Text('Sem ciclo')),
                          DropdownMenuItem(value: SchedulePreset.fiveByTwo, child: Text('5x2')),
                          DropdownMenuItem(value: SchedulePreset.sixByOne, child: Text('6x1')),
                          DropdownMenuItem(value: SchedulePreset.fourByThree, child: Text('4x3')),
                          DropdownMenuItem(value: SchedulePreset.twelveByThirtySix, child: Text('12x36')),
                        ],
                        onChanged: _applyPreset,
                      ),
                    if (_cycle != null) ...[
                      const SizedBox(height: 8),
                      Text('Ciclo de ${_cycle!.cycleDays} dias · início ${_cycleAnchor.asBrDate}'),
                      Wrap(
                        spacing: 8,
                        children: [
                          TextButton.icon(
                            onPressed: _pickCycleAnchor,
                            icon: const Icon(Icons.event),
                            label: const Text('Alterar início'),
                          ),
                          TextButton.icon(
                            onPressed: _editCycleWorkMinutes,
                            icon: const Icon(Icons.schedule),
                            label: Text('Jornada: ${Duration(minutes: _cycleWorkMinutes).asHoursMinutes}'),
                          ),
                        ],
                      ),
                    ],
                    Text(
                      'O ciclo repete a partir da data-âncora. Uma exceção cadastrada no calendário continua tendo prioridade.',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: colors.muted),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            OutlinedTile(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Carga horária contratual',
                      style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 6),
                  Text(
                    _contractLoad == null
                        ? 'Não configurada'
                        : '${switch (_contractLoad!.kind) {
                            ContractLoadKind.perDate => 'Por jornada/data',
                            ContractLoadKind.weekly => 'Semanal',
                            ContractLoadKind.monthly => 'Mensal',
                            ContractLoadKind.cycle => 'Ciclo de ${_contractLoad!.cycleDays} dias',
                          }} · ${Duration(minutes: _contractLoad!.minutes).asHoursMinutes}',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: colors.muted),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _editContractLoad,
                      icon: const Icon(Icons.tune),
                      label: const Text('Configurar carga'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => _save(settings),
              icon: const Icon(Icons.save_outlined),
              label: const Text('Salvar programação'),
            ),
            const SizedBox(height: 8),
            Text(
              'A programação específica de uma data tem prioridade sobre as regras recorrentes. A carga semanal, mensal ou por ciclo ainda não é distribuída automaticamente.',
              style: Theme.of(context)
                  .textTheme.bodySmall
                  ?.copyWith(color: colors.muted),
            ),
          ],
        ),
      ),
    );
  }
}
