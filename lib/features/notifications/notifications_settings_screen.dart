import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quero_que_voc_desenvolva/core/service/local_notification_service.dart';

import '../../ui/meu_ponto_app_bar.dart';

import '../../core/domain/models.dart';
import '../../core/providers/app_providers.dart';
import '../../motion/app_reveal.dart';
import '../../theme/app_chrome.dart';
import '../../theme/app_colors.dart';
import '../../ui/outlined_tile.dart';

class NotificationsSettingsScreen extends ConsumerWidget {
  const NotificationsSettingsScreen({super.key});

  Future<void> _pickTime(
    BuildContext context,
    WidgetRef ref,
    UserSettings settings,
    String field,
    String? current,
  ) async {
    final parts = (current ?? '08:00').split(':');
    final initial = TimeOfDay(
      hour: int.tryParse(parts[0]) ?? 8,
      minute: int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0,
    );
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked == null) return;
    final value =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    final next = switch (field) {
      'in' => settings.copyWith(remindClockIn: value),
      'break' => settings.copyWith(remindBreak: value),
      'return' => settings.copyWith(remindReturn: value),
      _ => settings.copyWith(remindClockOut: value),
    };
    await ref.read(settingsProvider.notifier).save(next);
    final today = ref.read(todayProvider).valueOrNull;
    await LocalNotificationService.instance.resync(next, today: today);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final settings =
        ref.watch(settingsProvider).valueOrNull ??
        UserSettings(schedules: UserSettings.defaultSchedules());

    return ChromeScope(
      top: colors.background,
      bottom: colors.background,
      child: Scaffold(
        appBar: meuPontoAppBar(context, title: 'Notificações'),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            AppReveal(
              index: 0,
              child: Text(
                'Lembretes no horário certo no aparelho (entrada, intervalo, retorno e saída). '
                'Em dia de folga da jornada, nada é agendado. Se a etapa já foi registrada, aquele aviso some.',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: colors.muted),
              ),
            ),
            const SizedBox(height: 16),
            AppReveal(
              index: 1,
              child: OutlinedTile(
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Ativar lembretes'),
                  subtitle: Text(
                    settings.scheduleFor(DateTime.now()).isWorkDay
                        ? 'Hoje é dia de trabalho na sua jornada'
                        : 'Hoje não é dia de trabalho — sem avisos',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  value: settings.notificationsEnabled,
                  onChanged: (v) async {
                    final next = settings.copyWith(notificationsEnabled: v);
                    await ref.read(settingsProvider.notifier).save(next);
                    final today = ref.read(todayProvider).valueOrNull;
                    await LocalNotificationService.instance.resync(
                      next,
                      today: today,
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 12),
            AppReveal(
              index: 2,
              child: OutlinedTile(
                child: Column(
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Entrada'),
                      trailing: Text(settings.remindClockIn ?? '08:00'),
                      onTap: () => _pickTime(
                        context,
                        ref,
                        settings,
                        'in',
                        settings.remindClockIn,
                      ),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Intervalo'),
                      trailing: Text(settings.remindBreak ?? '12:00'),
                      onTap: () => _pickTime(
                        context,
                        ref,
                        settings,
                        'break',
                        settings.remindBreak,
                      ),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Retorno'),
                      trailing: Text(settings.remindReturn ?? '13:00'),
                      onTap: () => _pickTime(
                        context,
                        ref,
                        settings,
                        'return',
                        settings.remindReturn,
                      ),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Saída'),
                      trailing: Text(settings.remindClockOut ?? '18:00'),
                      onTap: () => _pickTime(
                        context,
                        ref,
                        settings,
                        'out',
                        settings.remindClockOut,
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.restore),
                      title: const Text('Restaurar horários padrão'),
                      subtitle: const Text('08:00 · 12:00 · 13:00 · 18:00'),
                      onTap: () async {
                        final next = settings.copyWith(
                          remindClockIn: '08:00',
                          remindBreak: '12:00',
                          remindReturn: '13:00',
                          remindClockOut: '18:00',
                        );
                        await ref.read(settingsProvider.notifier).save(next);
                        final today = ref.read(todayProvider).valueOrNull;
                        await LocalNotificationService.instance.resync(
                          next,
                          today: today,
                        );
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Horários de lembrete restaurados.'),
                          ),
                        );
                      },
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
