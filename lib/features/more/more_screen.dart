import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:quero_que_voc_desenvolva/assets/app_assets.dart';

import '../../core/admin/app_user.dart';
import '../../core/cloud/cloud_sync_service.dart';
import '../../core/providers/admin_providers.dart';
import '../../core/providers/app_providers.dart';
import '../../core/providers/cloud_providers.dart';
import '../../motion/app_reveal.dart';
import '../../theme/app_chrome.dart';
import '../../theme/app_colors.dart';
import '../../ui/logo_bar.dart';
import '../../ui/outlined_tile.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final settings = ref.watch(settingsProvider).valueOrNull;
    final cloud = ref.watch(cloudUiProvider);
    final session = ref.watch(sessionUserProvider).valueOrNull;
    final name = (session?.displayName.trim().isNotEmpty == true)
        ? session!.displayName.trim()
        : ((settings?.displayName.trim().isNotEmpty ?? false)
              ? settings!.displayName.trim()
              : 'Você');
    final cloudSubtitle = switch (cloud.status) {
      CloudSyncStatus.needsConfig => 'Ligar Firebase para sincronizar',
      CloudSyncStatus.signedOut => 'Entrar para sincronizar na nuvem',
      CloudSyncStatus.syncing => 'Sincronizando…',
      CloudSyncStatus.synced =>
        cloud.email?.isNotEmpty == true
            ? 'Conectado · ${cloud.email}'
            : 'Sincronizado na nuvem',
      CloudSyncStatus.error => 'Falha na sincronização — toque para tentar',
      CloudSyncStatus.offlineLocal => 'Só neste aparelho',
      CloudSyncStatus.idle => 'Conta na nuvem',
    };
    final accountSubtitle = session == null
        ? 'Criar conta principal ou entrar'
        : (session.isPrincipal
              ? 'Conta principal · ${session.email}'
              : (session.isAdmin
                    ? 'Administrador · ${session.email}'
                    : switch (session.status) {
                        AppUserStatus.pending => 'Pendente · ${session.email}',
                        AppUserStatus.blocked => 'Bloqueada · ${session.email}',
                        AppUserStatus.active => 'Membro · ${session.email}',
                      }));

    Widget section(String title, List<Widget> children) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8, top: 8),
            child: Text(
              title,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: colors.muted,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          OutlinedTile(
            padding: EdgeInsets.zero,
            child: Column(children: children),
          ),
        ],
      );
    }

    Widget row({
      required IconData icon,
      required String label,
      required VoidCallback onTap,
      String? subtitle,
      Color? iconColor,
    }) {
      return ListTile(
        leading: Icon(icon, color: iconColor ?? AppColors.primaryDark),
        title: Text(label),
        subtitle: subtitle == null ? null : Text(subtitle),
        trailing: Icon(Icons.chevron_right, color: colors.muted),
        onTap: onTap,
      );
    }

    return ChromeScope(
      top: colors.background,
      bottom: colors.surface,
      child: Scaffold(
        appBar: LogoBar(
          title: 'Mais',
          actions: [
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
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: AppColors.primarySoft,
                      child: Text(
                        name.characters.first.toUpperCase(),
                        style: const TextStyle(
                          color: AppColors.primaryDark,
                          fontWeight: FontWeight.w800,
                          fontSize: 22,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            session == null
                                ? 'Controle pessoal · sem conta'
                                : (session.isPrincipal
                                      ? 'Administrador principal'
                                      : accountSubtitle),
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: colors.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            AppReveal(
              index: 1,
              child: section('Ferramentas', [
                row(
                  icon: Icons.assessment_outlined,
                  label: 'Relatórios',
                  onTap: () => context.push('/reports'),
                ),
                const Divider(height: 1),
                row(
                  icon: Icons.account_balance_wallet_outlined,
                  label: 'Banco de horas',
                  onTap: () => context.push('/time-bank'),
                ),
                const Divider(height: 1),
                row(
                  icon: Icons.schedule_outlined,
                  label: 'Simular saída',
                  onTap: () => context.push('/simulator'),
                ),
                const Divider(height: 1),
                row(
                  icon: Icons.lock_clock_outlined,
                  label: 'Fechar mês',
                  onTap: () => context.push('/month-close'),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            AppReveal(
              index: 2,
              child: section('Configurações', [
                row(
                  icon: Icons.tune_outlined,
                  label: 'Preferências',
                  onTap: () => context.push('/settings'),
                ),
                const Divider(height: 1),
                row(
                  icon: Icons.work_outline,
                  label: 'Jornada semanal',
                  onTap: () => context.push('/schedule'),
                ),
                const Divider(height: 1),
                row(
                  icon: Icons.notifications_outlined,
                  label: 'Notificações',
                  onTap: () => context.push('/notifications'),
                ),
                const Divider(height: 1),
                row(
                  icon: Icons.fingerprint,
                  label: 'Segurança',
                  onTap: () => context.push('/security'),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            AppReveal(
              index: 3,
              child: section('Contas', [
                row(
                  icon: Icons.manage_accounts_outlined,
                  label: session == null
                      ? 'Criar / entrar na conta'
                      : 'Minha conta',
                  subtitle: accountSubtitle,
                  onTap: () {
                    if (session != null && !session.canUseApp) {
                      context.push('/account-status');
                    } else {
                      context.push('/sign-in');
                    }
                  },
                ),
                if (session != null &&
                    session.isAdmin &&
                    session.canUseApp) ...[
                  const Divider(height: 1),
                  row(
                    icon: Icons.admin_panel_settings_outlined,
                    label: 'Administração',
                    subtitle: 'Contas vinculadas e quem está usando',
                    onTap: () => context.push('/admin'),
                  ),
                ],
                if (session != null) ...[
                  const Divider(height: 1),
                  row(
                    icon: Icons.logout,
                    label: 'Sair da conta',
                    onTap: () async {
                      await ref.read(sessionUserProvider.notifier).signOut();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Saiu da conta.')),
                      );
                    },
                  ),
                ],
              ]),
            ),
            const SizedBox(height: 12),
            AppReveal(
              index: 4,
              child: section('Nuvem', [
                row(
                  icon: Icons.cloud_outlined,
                  label: 'Sincronização Firebase',
                  subtitle: cloudSubtitle,
                  onTap: () => context.push('/settings'),
                ),
                if (cloud.status == CloudSyncStatus.synced) ...[
                  const Divider(height: 1),
                  row(
                    icon: Icons.sync,
                    label: 'Sincronizar agora',
                    onTap: () => ref.read(cloudUiProvider.notifier).syncNow(),
                  ),
                ],
              ]),
            ),
            const SizedBox(height: 12),
            AppReveal(
              index: 5,
              child: section('Dados', [
                row(
                  icon: Icons.backup_outlined,
                  label: 'Backup',
                  onTap: () => context.push('/backup'),
                ),
                const Divider(height: 1),
                row(
                  icon: Icons.privacy_tip_outlined,
                  label: 'Privacidade',
                  onTap: () => context.push('/privacy'),
                ),
              ]),
            ),
            const SizedBox(height: 20),
            AppReveal(
              index: 6,
              child: Center(
                child: Column(
                  children: [
                    SvgPicture.asset(AppAssets.logoMark, width: 36, height: 36),
                    const SizedBox(height: 8),
                    Text(
                      'Meu Ponto · controle pessoal',
                      style: Theme.of(
                        context,
                      ).textTheme.labelMedium?.copyWith(color: colors.muted),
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
