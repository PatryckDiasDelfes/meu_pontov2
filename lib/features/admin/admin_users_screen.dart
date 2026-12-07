import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/admin/app_user.dart';
import '../../core/extensions/duration_format.dart';
import '../../core/providers/admin_providers.dart';
import '../../motion/app_reveal.dart';
import '../../theme/app_chrome.dart';
import '../../theme/app_colors.dart';
import '../../ui/meu_ponto_app_bar.dart';
import '../../ui/outlined_tile.dart';

class AdminUsersScreen extends ConsumerWidget {
  const AdminUsersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final me = ref.watch(sessionUserProvider).valueOrNull;
    final usersAsync = ref.watch(adminUsersProvider);
    final inviteAsync = ref.watch(inviteCodeProvider);

    if (me == null || !me.isAdmin || !me.canUseApp) {
      return ChromeScope(
        top: colors.background,
        bottom: colors.background,
        child: Scaffold(
          appBar: meuPontoAppBar(context, title: 'Administração'),
          body: const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Só o administrador pode ver e gerenciar as contas vinculadas.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      );
    }

    return ChromeScope(
      top: colors.background,
      bottom: colors.background,
      child: Scaffold(
        appBar: meuPontoAppBar(context, title: 'Administração'),
        body: RefreshIndicator(
          onRefresh: () async {
            await ref.read(sessionUserProvider.notifier).reload();
            ref.invalidate(adminUsersProvider);
            ref.invalidate(inviteCodeProvider);
          },
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              AppReveal(
                index: 0,
                child: OutlinedTile(
                  color: AppColors.primaryWash,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        me.isPrincipal
                            ? 'Você é o administrador principal'
                            : 'Você é administrador',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        me.email,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Aqui você vê todas as contas vinculadas, quem está usando agora e controla o acesso.',
                        style: Theme.of(
                          context,
                        ).textTheme.bodySmall?.copyWith(color: colors.muted),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              usersAsync.when(
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => Text('$e'),
                data: (users) {
                  final active = users
                      .where((u) => u.status == AppUserStatus.active)
                      .length;
                  final pending = users
                      .where((u) => u.status == AppUserStatus.pending)
                      .length;
                  final blocked = users
                      .where((u) => u.status == AppUserStatus.blocked)
                      .length;
                  final usingNow = users.where((u) => u.isUsingNow).toList();
                  final sessionId = me.id;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppReveal(
                        index: 1,
                        child: OutlinedTile(
                          child: Row(
                            children: [
                              _Stat(label: 'Total', value: '${users.length}'),
                              _Stat(label: 'Ativas', value: '$active'),
                              _Stat(label: 'Pendentes', value: '$pending'),
                              _Stat(label: 'Bloqueadas', value: '$blocked'),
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
                                'Quem está usando',
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              const SizedBox(height: 8),
                              if (usingNow.isEmpty)
                                Text(
                                  'Ninguém ativo nos últimos 15 minutos.',
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(color: colors.muted),
                                )
                              else
                                for (final u in usingNow)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.circle,
                                          size: 10,
                                          color: colors.success,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            u.id == sessionId
                                                ? '${_name(u)} · neste aparelho agora'
                                                : _name(u),
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodyMedium
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w600,
                                                ),
                                          ),
                                        ),
                                        Text(
                                          u.isAdmin ? 'Admin' : 'User',
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelMedium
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
                      Text(
                        'Contas vinculadas',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      if (users.isEmpty)
                        const Text('Nenhuma conta ainda.')
                      else
                        for (var i = 0; i < users.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: AppReveal(
                              index: i + 3,
                              child: _UserCard(
                                user: users[i],
                                me: me,
                                isOnThisDevice: users[i].id == sessionId,
                              ),
                            ),
                          ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 8),
              AppReveal(
                index: 20,
                child: OutlinedTile(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Código de convite',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Novas contas entram com este código e ficam pendentes até você aprovar.',
                        style: Theme.of(
                          context,
                        ).textTheme.bodySmall?.copyWith(color: colors.muted),
                      ),
                      const SizedBox(height: 12),
                      inviteAsync.when(
                        loading: () => const LinearProgressIndicator(),
                        error: (e, _) => Text('$e'),
                        data: (code) => Row(
                          children: [
                            Expanded(
                              child: Text(
                                code,
                                style: Theme.of(context).textTheme.headlineSmall
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Copiar',
                              onPressed: () async {
                                await Clipboard.setData(
                                  ClipboardData(text: code),
                                );
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Código copiado.'),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.copy),
                            ),
                            TextButton(
                              onPressed: () async {
                                final next = await ref
                                    .read(sessionUserProvider.notifier)
                                    .rotateInvite();
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Novo código: $next')),
                                );
                              },
                              child: const Text('Trocar'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _name(AppUser u) =>
      u.displayName.trim().isEmpty ? u.email : u.displayName.trim();
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          Text(label, style: Theme.of(context).textTheme.labelSmall),
        ],
      ),
    );
  }
}

class _UserCard extends ConsumerWidget {
  const _UserCard({
    required this.user,
    required this.me,
    required this.isOnThisDevice,
  });

  final AppUser user;
  final AppUser me;
  final bool isOnThisDevice;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final statusLabel = switch (user.status) {
      AppUserStatus.pending => 'Pendente',
      AppUserStatus.active => 'Ativa',
      AppUserStatus.blocked => 'Bloqueada',
    };
    final statusColor = switch (user.status) {
      AppUserStatus.pending => colors.warning,
      AppUserStatus.active => colors.success,
      AppUserStatus.blocked => colors.danger,
    };
    final roleLabel = user.isPrincipal
        ? 'Admin principal'
        : (user.isAdmin ? 'Admin' : 'User');
    final seen = user.lastSeenAt;

    return OutlinedTile(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.displayName.isEmpty ? user.email : user.displayName,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    Text(
                      user.email,
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: colors.muted),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            [
              roleLabel,
              if (user.isUsingNow) 'usando agora',
              if (isOnThisDevice) 'neste aparelho',
              'desde ${user.createdAt.asBrDate}',
            ].join(' · '),
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(color: colors.muted),
          ),
          Text(
            seen == null
                ? 'Ainda não entrou'
                : 'Último acesso: ${seen.asBrDateTime}',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: colors.muted),
          ),
          if (!user.isPrincipal || user.id != me.id) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                if (user.status == AppUserStatus.pending)
                  FilledButton(
                    onPressed: () => _act(
                      context,
                      ref,
                      () => ref
                          .read(sessionUserProvider.notifier)
                          .setStatus(user.id, AppUserStatus.active),
                      'Conta aprovada.',
                    ),
                    child: const Text('Aprovar'),
                  ),
                if (user.status == AppUserStatus.active && !user.isPrincipal)
                  OutlinedButton(
                    onPressed: () => _act(
                      context,
                      ref,
                      () => ref
                          .read(sessionUserProvider.notifier)
                          .setStatus(user.id, AppUserStatus.blocked),
                      'Conta bloqueada.',
                    ),
                    child: const Text('Bloquear'),
                  ),
                if (user.status == AppUserStatus.blocked)
                  FilledButton.tonal(
                    onPressed: () => _act(
                      context,
                      ref,
                      () => ref
                          .read(sessionUserProvider.notifier)
                          .setStatus(user.id, AppUserStatus.active),
                      'Conta reativada.',
                    ),
                    child: const Text('Reativar'),
                  ),
                if (me.isPrincipal && !user.isPrincipal)
                  TextButton(
                    onPressed: () => _act(
                      context,
                      ref,
                      () => ref
                          .read(sessionUserProvider.notifier)
                          .setRole(
                            user.id,
                            user.isAdmin
                                ? AppUserRole.member
                                : AppUserRole.admin,
                          ),
                      user.isAdmin ? 'Agora é user.' : 'Agora é administrador.',
                    ),
                    child: Text(user.isAdmin ? 'Tornar user' : 'Tornar admin'),
                  ),
                if (!user.isPrincipal)
                  TextButton(
                    onPressed: () async {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Remover conta?'),
                          content: Text(
                            'Remove ${user.email} das contas vinculadas. Não dá para desfazer.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Cancelar'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Remover'),
                            ),
                          ],
                        ),
                      );
                      if (ok != true || !context.mounted) return;
                      await _act(
                        context,
                        ref,
                        () => ref
                            .read(sessionUserProvider.notifier)
                            .removeUser(user.id),
                        'Conta removida.',
                      );
                    },
                    child: Text(
                      'Remover',
                      style: TextStyle(color: colors.danger),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _act(
    BuildContext context,
    WidgetRef ref,
    Future<String?> Function() run,
    String okMessage,
  ) async {
    final err = await run();
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(err ?? okMessage)));
  }
}
