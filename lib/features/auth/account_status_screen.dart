import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/admin/app_user.dart';
import '../../core/providers/admin_providers.dart';
import '../../motion/app_reveal.dart';
import '../../theme/app_chrome.dart';
import '../../theme/app_colors.dart';
import '../../ui/outlined_tile.dart';

class AccountStatusScreen extends ConsumerWidget {
  const AccountStatusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final user = ref.watch(sessionUserProvider).valueOrNull;

    final title = switch (user?.status) {
      AppUserStatus.pending => 'Aguardando aprovação',
      AppUserStatus.blocked => 'Conta bloqueada',
      _ => 'Conta',
    };
    final body = switch (user?.status) {
      AppUserStatus.pending =>
        'Sua conta foi criada e espera o administrador principal aprovar o acesso. '
            'Enquanto isso, o ponto fica bloqueado neste perfil.',
      AppUserStatus.blocked =>
        'O administrador bloqueou esta conta. Fale com quem gerencia o Meu Ponto.',
      _ => 'Entre com uma conta ativa para continuar.',
    };

    return ChromeScope(
      top: colors.background,
      bottom: colors.background,
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Spacer(),
                AppReveal(
                  index: 0,
                  child: OutlinedTile(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          body,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: colors.muted, height: 1.45),
                        ),
                        if (user != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            user.email,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: () async {
                    await ref.read(sessionUserProvider.notifier).signOut();
                    if (!context.mounted) return;
                    context.go('/sign-in');
                  },
                  child: const Text('Sair e trocar de conta'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () =>
                      ref.read(sessionUserProvider.notifier).reload(),
                  child: const Text('Verificar de novo'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
