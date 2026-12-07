import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import 'app_lock.dart';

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
    var input = '';
    final pin = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Definir PIN'),
        content: TextField(
          onChanged: (value) => input = value,
          obscureText: true,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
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
            onPressed: () => Navigator.pop(ctx, input),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    if (!mounted || pin == null) return;
    if (pin.length < 4 || pin.length > 6) {
      _message('Escolha um PIN de 4 a 6 dígitos.');
      return;
    }
    setState(() => _busy = true);
    try {
      await _storage.write(key: appPinKey, value: pin);
      await ref
          .read(settingsProvider.notifier)
          .save(settings.copyWith(securityEnabled: true));
      _message('PIN ativado.');
    } catch (_) {
      _message('Não foi possível ativar o PIN neste aparelho.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleBiometrics(UserSettings settings, bool value) async {
    if (value) {
      try {
        final can = (await _auth.getAvailableBiometrics()).isNotEmpty;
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

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _removePin(UserSettings settings) async {
    setState(() => _busy = true);
    try {
      await ref
          .read(settingsProvider.notifier)
          .save(
            settings.copyWith(securityEnabled: false, useBiometrics: false),
          );
      await _storage.delete(key: appPinKey);
      _message('PIN desativado.');
    } catch (_) {
      _message('Não foi possível desativar o PIN.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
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
                'Use um PIN para bloquear a tela do app neste aparelho.',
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
                                await _removePin(settings);
                              }
                            },
                    ),
                    if (supportsAppBiometrics)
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
