import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../ui/meu_ponto_app_bar.dart';
import 'package:local_auth/local_auth.dart';

import '../../core/domain/models.dart';
import '../../core/providers/app_providers.dart';
import '../../motion/app_reveal.dart';
import '../../theme/app_chrome.dart';
import '../../theme/app_colors.dart';
import '../../ui/outlined_tile.dart';

class SecurityScreen extends ConsumerStatefulWidget {
  const SecurityScreen({super.key});

  @override
  ConsumerState<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends ConsumerState<SecurityScreen> {
  final _storage = const FlutterSecureStorage();
  final _auth = LocalAuthentication();
  bool _busy = false;

  Future<void> _setPin(UserSettings settings) async {
    final ctrl = TextEditingController();
    final pin = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Definir PIN'),
        content: TextField(
          controller: ctrl,
          obscureText: true,
          keyboardType: TextInputType.number,
          maxLength: 6,
          decoration: const InputDecoration(hintText: '4 a 6 dígitos'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    if (pin == null || pin.length < 4) return;
    setState(() => _busy = true);
    try {
      await _storage.write(key: 'meu_ponto_pin', value: pin);
      await ref
          .read(settingsProvider.notifier)
          .save(settings.copyWith(securityEnabled: true));
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('PIN ativado.')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleBiometrics(UserSettings settings, bool value) async {
    if (value) {
      try {
        final can =
            await _auth.canCheckBiometrics || await _auth.isDeviceSupported();
        if (!can) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Biometria não disponível neste aparelho.'),
            ),
          );
          return;
        }
      } catch (_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Biometria não disponível neste ambiente.'),
          ),
        );
        return;
      }
    }
    await ref
        .read(settingsProvider.notifier)
        .save(settings.copyWith(useBiometrics: value));
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final settings =
        ref.watch(settingsProvider).valueOrNull ??
        UserSettings(schedules: UserSettings.defaultSchedules());

    return ChromeScope(
      top: colors.background,
      bottom: colors.background,
      child: Scaffold(
        appBar: meuPontoAppBar(context, title: 'Segurança'),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            AppReveal(
              index: 0,
              child: Text(
                'Proteção opcional. Sem PIN, o app abre normalmente.',
                style: Theme.of(
                  context,
                ).textTheme.bodyLarge?.copyWith(color: colors.muted),
              ),
            ),
            const SizedBox(height: 16),
            AppReveal(
              index: 1,
              child: OutlinedTile(
                child: Column(
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Proteger com PIN'),
                      value: settings.securityEnabled,
                      onChanged: _busy
                          ? null
                          : (v) async {
                              if (v) {
                                await _setPin(settings);
                              } else {
                                await _storage.delete(key: 'meu_ponto_pin');
                                await ref
                                    .read(settingsProvider.notifier)
                                    .save(
                                      settings.copyWith(
                                        securityEnabled: false,
                                        useBiometrics: false,
                                      ),
                                    );
                              }
                            },
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Usar biometria / Face ID'),
                      subtitle: const Text('Quando disponível no aparelho'),
                      value: settings.useBiometrics,
                      onChanged: settings.securityEnabled
                          ? (v) => _toggleBiometrics(settings, v)
                          : null,
                    ),
                    if (settings.securityEnabled)
                      TextButton(
                        onPressed: () => _setPin(settings),
                        child: const Text('Alterar PIN'),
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
