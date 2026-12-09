import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/admin_providers.dart';
import '../../motion/app_reveal.dart';
import '../../theme/app_chrome.dart';
import '../../theme/app_colors.dart';
import '../../ui/meu_ponto_app_bar.dart';
import '../../ui/outlined_tile.dart';

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  final _invite = TextEditingController();
  var _register = false;
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    _invite.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final password = _password.text;
    if (_busy) return;
    if (email.isEmpty || password.length < 6) {
      setState(() => _error = 'Informe e-mail e senha (mín. 6 caracteres).');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });

    String? err;
    try {
      final hasPrincipal = await ref.read(hasPrincipalProvider.future);
      if (_register) {
        err = hasPrincipal
            ? await ref
                  .read(sessionUserProvider.notifier)
                  .register(
                    email: email,
                    displayName: _name.text.trim(),
                    password: password,
                    inviteCode: _invite.text.trim(),
                  )
            : await ref
                  .read(sessionUserProvider.notifier)
                  .claimPrincipal(
                    email: email,
                    displayName: _name.text.trim(),
                    password: password,
                  );
      } else {
        err = await ref
            .read(sessionUserProvider.notifier)
            .signIn(email: email, password: password);
      }
    } catch (_) {
      err = 'Não foi possível acessar a conta neste aparelho. Tente novamente.';
    }

    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = err;
    });
    if (err != null) return;

    final user = ref.read(sessionUserProvider).valueOrNull;
    if (user == null) {
      context.go('/sign-in');
      return;
    }
    if (!user.canUseApp) {
      context.go('/account-status');
      return;
    }
    context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final hasPrincipal = ref.watch(hasPrincipalProvider).valueOrNull ?? true;

    return ChromeScope(
      top: colors.background,
      bottom: colors.background,
      child: Scaffold(
        appBar: meuPontoAppBar(context, title: 'Conta'),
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
                      !hasPrincipal && _register
                          ? 'Criar conta principal'
                          : (_register ? 'Criar conta' : 'Entrar'),
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      !hasPrincipal
                          ? 'A primeira conta administra os perfis locais deste aparelho.'
                          : (_register
                                ? 'Use o código de convite do administrador. Sua conta fica pendente até a aprovação.'
                                : 'Entre com o e-mail da sua conta no Meu Ponto.'),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: colors.muted,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            AppReveal(
              index: 1,
              child: OutlinedTile(
                child: Column(
                  children: [
                    if (_register) ...[
                      TextField(
                        controller: _name,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(labelText: 'Nome'),
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      decoration: const InputDecoration(labelText: 'E-mail'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _password,
                      obscureText: true,
                      autofillHints: const [AutofillHints.password],
                      decoration: const InputDecoration(labelText: 'Senha'),
                    ),
                    if (_register && hasPrincipal) ...[
                      const SizedBox(height: 12),
                      TextField(
                        controller: _invite,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                          labelText: 'Código de convite',
                        ),
                      ),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(_error!, style: TextStyle(color: colors.danger)),
                    ],
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _busy ? null : _submit,
                        child: Text(
                          _busy
                              ? 'Aguarde…'
                              : (_register
                                    ? (!hasPrincipal
                                          ? 'Criar conta principal'
                                          : 'Criar conta')
                                    : 'Entrar'),
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                              _register = !_register;
                              _error = null;
                            }),
                      child: Text(
                        _register
                            ? 'Já tenho conta — entrar'
                            : (!hasPrincipal
                                  ? 'Criar a conta principal'
                                  : 'Criar conta nova'),
                      ),
                    ),
                    TextButton(
                      onPressed: () => context.go('/home'),
                      child: const Text(
                        'Continuar sem conta (só neste aparelho)',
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
