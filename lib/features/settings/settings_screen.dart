import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../ui/meu_ponto_app_bar.dart';

import '../../core/cloud/cloud_sync_service.dart';
import '../../core/domain/models.dart';
import '../../core/extensions/duration_format.dart';
import '../../core/providers/app_providers.dart';
import '../../core/providers/cloud_providers.dart';
import '../../motion/app_reveal.dart';
import '../../theme/app_chrome.dart';
import '../../theme/app_colors.dart';
import '../../ui/outlined_tile.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late final TextEditingController _name;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final s = ref.read(settingsProvider).valueOrNull;
      _name.text = s?.displayName ?? '';
    });
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final settings =
        ref.watch(settingsProvider).valueOrNull ??
        UserSettings(schedules: UserSettings.defaultSchedules());
    final themeMode = ref.watch(themeModeProvider);
    final cloud = ref.watch(cloudUiProvider);

    return ChromeScope(
      top: colors.background,
      bottom: colors.background,
      child: Scaffold(
        appBar: meuPontoAppBar(context, title: 'Configurações'),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            AppReveal(
              index: 0,
              child: OutlinedTile(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Perfil',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _name,
                      decoration: const InputDecoration(labelText: 'Nome'),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton(
                        onPressed: () async {
                          await ref
                              .read(settingsProvider.notifier)
                              .save(
                                settings.copyWith(
                                  displayName: _name.text.trim(),
                                ),
                              );
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Nome salvo.')),
                          );
                        },
                        child: const Text('Salvar'),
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Nuvem',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      cloud.status == CloudSyncStatus.synced
                          ? 'Conta: ${cloud.email ?? 'conectada'}'
                          : 'Sem conta — os dados ficam só neste aparelho até você entrar.',
                      style: Theme.of(
                        context,
                      ).textTheme.bodyMedium?.copyWith(color: colors.muted),
                    ),
                    const SizedBox(height: 8),
                    if (cloud.status == CloudSyncStatus.synced) ...[
                      Row(
                        children: [
                          TextButton(
                            onPressed: () =>
                                ref.read(cloudUiProvider.notifier).syncNow(),
                            child: const Text('Sincronizar'),
                          ),
                          TextButton(
                            onPressed: () async {
                              await ref
                                  .read(cloudUiProvider.notifier)
                                  .signOut();
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Saiu da conta. Dados locais mantidos.',
                                  ),
                                ),
                              );
                            },
                            child: const Text('Sair da conta'),
                          ),
                        ],
                      ),
                    ] else
                      Align(
                        alignment: Alignment.centerLeft,
                        child: FilledButton.tonal(
                          onPressed: () => context.push('/sign-in'),
                          child: const Text('Entrar ou criar conta'),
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
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Aparência',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    RadioListTile<ThemeMode>(
                      title: const Text('Claro'),
                      value: ThemeMode.light,
                      groupValue: themeMode,
                      onChanged: (v) =>
                          ref.read(themeModeProvider.notifier).setMode(v!),
                    ),
                    RadioListTile<ThemeMode>(
                      title: const Text('Escuro'),
                      value: ThemeMode.dark,
                      groupValue: themeMode,
                      onChanged: (v) =>
                          ref.read(themeModeProvider.notifier).setMode(v!),
                    ),
                    RadioListTile<ThemeMode>(
                      title: const Text('Seguir sistema'),
                      value: ThemeMode.system,
                      groupValue: themeMode,
                      onChanged: (v) =>
                          ref.read(themeModeProvider.notifier).setMode(v!),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            AppReveal(
              index: 3,
              child: OutlinedTile(
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Jornada pode atravessar a meia-noite'),
                  subtitle: const Text('Turnos noturnos'),
                  value: settings.allowOvernight,
                  onChanged: (v) => ref
                      .read(settingsProvider.notifier)
                      .save(settings.copyWith(allowOvernight: v)),
                ),
              ),
            ),
            const SizedBox(height: 12),
            AppReveal(
              index: 4,
              child: OutlinedTile(
                onTap: () => context.push('/schedule'),
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Jornada semanal'),
                  trailing: Icon(Icons.chevron_right),
                ),
              ),
            ),
            const SizedBox(height: 12),
            AppReveal(
              index: 5,
              child: OutlinedTile(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Banco inicial: ${settings.initialBank.asSignedHoursMinutes}',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () async {
                        final ctrl = TextEditingController(
                          text: '${settings.initialBank.inMinutes}',
                        );
                        final minutes = await showDialog<int>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Saldo inicial (minutos)'),
                            content: TextField(
                              controller: ctrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                hintText: 'Ex.: 155 ou -80',
                              ),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: const Text('Cancelar'),
                              ),
                              FilledButton(
                                onPressed: () =>
                                    Navigator.pop(ctx, int.tryParse(ctrl.text)),
                                child: const Text('Salvar'),
                              ),
                            ],
                          ),
                        );
                        if (minutes == null) return;
                        await ref
                            .read(settingsProvider.notifier)
                            .save(
                              settings.copyWith(
                                initialBank: Duration(minutes: minutes),
                              ),
                            );
                      },
                      child: const Text('Alterar saldo inicial'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            AppReveal(
              index: 6,
              child: OutlinedTile(
                onTap: () => context.push('/backup'),
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Backup e dados'),
                  trailing: Icon(Icons.chevron_right),
                ),
              ),
            ),
            const SizedBox(height: 12),
            AppReveal(
              index: 7,
              child: OutlinedTile(
                borderColor: colors.danger.withValues(alpha: 0.4),
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Apagar todos os dados',
                    style: TextStyle(color: colors.danger),
                  ),
                  onTap: () async {
                    final ctrl = TextEditingController();
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Apagar tudo?'),
                        content: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'Sugestão: exporte um backup antes. Digite APAGAR para confirmar.',
                            ),
                            const SizedBox(height: 12),
                            TextField(controller: ctrl),
                          ],
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Cancelar'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(
                              ctx,
                              ctrl.text.trim().toUpperCase() == 'APAGAR',
                            ),
                            child: const Text('Apagar'),
                          ),
                        ],
                      ),
                    );
                    if (ok != true) return;
                    final db = await ref.read(databaseProvider.future);
                    await db.wipeAll();
                    await ref.read(settingsProvider.notifier).reload();
                    await ref.read(workDaysProvider.notifier).refresh();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Dados apagados.')),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
