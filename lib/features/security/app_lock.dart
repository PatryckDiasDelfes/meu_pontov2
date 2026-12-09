import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

import '../../core/providers/app_providers.dart';

const appPinKey = 'meu_ponto_pin';

bool get supportsAppBiometrics =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.windows);

class AppLock extends ConsumerStatefulWidget {
  const AppLock({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AppLock> createState() => _AppLockState();
}

class _AppLockState extends ConsumerState<AppLock> with WidgetsBindingObserver {
  final _input = TextEditingController();
  final _storage = const FlutterSecureStorage();
  final _auth = LocalAuthentication();
  bool _unlocked = false;
  bool _checking = false;
  int _attempts = 0;
  DateTime? _retryAfter;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _input.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden && !_checking && _unlocked) {
      setState(() {
        _unlocked = false;
        _error = null;
        _input.clear();
      });
    }
  }

  Future<void> _unlock({required bool biometric}) async {
    if (_checking) return;
    final retryAfter = _retryAfter;
    if (!biometric &&
        retryAfter != null &&
        DateTime.now().isBefore(retryAfter)) {
      setState(() => _error = 'Aguarde alguns segundos para tentar de novo.');
      return;
    }
    setState(() {
      _checking = true;
      _error = null;
    });
    final input = _input.text;
    try {
      final accepted = biometric
          ? await _auth.authenticate(
              localizedReason: 'Desbloqueie o Meu Ponto',
              options: const AuthenticationOptions(biometricOnly: true),
            )
          : await _storage.read(key: appPinKey) == input;
      if (!mounted) return;
      _input.clear();
      if (accepted) {
        setState(() {
          _unlocked = true;
          _attempts = 0;
          _retryAfter = null;
        });
      } else {
        if (!biometric && ++_attempts >= 5) {
          _retryAfter = DateTime.now().add(const Duration(seconds: 30));
          _attempts = 0;
        }
        setState(
          () => _error = biometric
              ? 'Use seu PIN para desbloquear.'
              : 'PIN incorreto.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Não foi possível verificar. Tente novamente.');
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final enabled = settings.valueOrNull?.securityEnabled ?? false;
    final locked = enabled && !_unlocked;
    ref.listen(settingsProvider, (previous, next) {
      if (previous?.valueOrNull?.securityEnabled !=
          next.valueOrNull?.securityEnabled) {
        _unlocked = false;
      }
    });

    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: locked || settings.isLoading,
          child: ExcludeFocus(
            excluding: locked || settings.isLoading,
            child: widget.child,
          ),
        ),
        if (settings.isLoading)
          const Scaffold(body: Center(child: CircularProgressIndicator())),
        if (locked)
          Scaffold(
            body: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 360),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Desbloquear Meu Ponto',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _input,
                          obscureText: true,
                          enableInteractiveSelection: false,
                          contextMenuBuilder: null,
                          maxLength: 6,
                          enabled: !_checking,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: InputDecoration(
                            labelText: 'PIN',
                            errorText: _error,
                          ),
                          onSubmitted: (_) => _unlock(biometric: false),
                        ),
                        FilledButton(
                          onPressed: _checking
                              ? null
                              : () => _unlock(biometric: false),
                          child: const Text('Desbloquear'),
                        ),
                        if (supportsAppBiometrics &&
                            settings.valueOrNull!.useBiometrics)
                          TextButton(
                            onPressed: _checking
                                ? null
                                : () => _unlock(biometric: true),
                            child: const Text('Usar biometria'),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
