import 'package:flutter/material.dart';

import '../../ui/meu_ponto_app_bar.dart';

import '../../motion/app_reveal.dart';
import '../../theme/app_chrome.dart';
import '../../theme/app_colors.dart';
import '../../ui/outlined_tile.dart';

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return ChromeScope(
      top: colors.background,
      bottom: colors.background,
      child: Scaffold(
        appBar: meuPontoAppBar(context, title: 'Privacidade'),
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
                      'Privacidade',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Os registros de ponto ficam no aparelho. Contas (administrador e membros) também são guardadas aqui, com senha protegida.',
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'O Meu Ponto é um controle pessoal de jornada. '
                      'Não substitui o sistema oficial de ponto da empresa. '
                      'O administrador principal aprova quem pode usar o app e pode bloquear contas.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: colors.muted,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Sem conta, o ponto continua só neste aparelho. '
                      'Backups manuais só saem quando você exporta e compartilha. '
                      'Sincronização na nuvem Firebase é opcional e só com o projeto ligado.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: colors.muted,
                        height: 1.45,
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
