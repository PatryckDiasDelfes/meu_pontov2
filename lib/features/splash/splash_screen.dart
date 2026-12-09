import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:quero_que_voc_desenvolva/core/service/local_notification_service.dart';

import '../../assets/app_assets.dart';
import '../../core/providers/admin_providers.dart';
import '../../core/providers/app_providers.dart';
import '../../motion/app_brand_mark.dart';
import '../../motion/app_reveal.dart';
import '../../theme/app_chrome.dart';
import '../../theme/app_colors.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  bool _failed = false;
  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot({bool retry = false}) async {
    try {
      await _openApp(retry: retry);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _retry() {
    setState(() => _failed = false);
    ref.invalidate(databaseProvider);
    _boot(retry: true);
  }

  Future<void> _openApp({required bool retry}) async {
    final settingsNotifier = ref.read(settingsProvider.notifier);
    final daysNotifier = ref.read(workDaysProvider.notifier);
    final sessionNotifier = ref.read(sessionUserProvider.notifier);
    await Future.wait([
      retry ? settingsNotifier.reload() : settingsNotifier.initialLoad,
      retry ? daysNotifier.refresh() : daysNotifier.initialLoad,
      retry ? sessionNotifier.reload() : sessionNotifier.initialLoad,
    ]);
    if (!mounted) return;
    final settings = ref.read(settingsProvider).requireValue;
    ref.read(workDaysProvider).requireValue;
    final session = ref.read(sessionUserProvider).requireValue;
    final today = ref.read(todayProvider).valueOrNull;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      LocalNotificationService.instance.resync(settings, today: today);
    });
    if (!settings.onboardingDone) {
      context.go('/onboarding');
      return;
    }
    if (session != null && !session.canUseApp) {
      context.go('/account-status');
      return;
    }
    context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    return ChromeScope(
      top: AppColors.primaryWash,
      bottom: AppColors.primaryWash,
      child: Scaffold(
        backgroundColor: AppColors.primaryWash,
        body: Center(
          child: AppReveal(
            index: 0,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SvgPicture.asset(AppAssets.logoMark, width: 88, height: 88),
                const SizedBox(height: 16),
                Text(
                  'Meu Ponto',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: AppColors.primaryDark,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Seu controle pessoal de jornada',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: AppColors.muted),
                ),
                const SizedBox(height: 24),
                if (_failed) ...[
                  const Text('Não foi possível abrir os dados locais.'),
                  TextButton(
                    onPressed: _retry,
                    child: const Text('Tentar novamente'),
                  ),
                ] else
                  AppBrandMark.fromSvgPath(
                    'M32 16v18l12 8',
                    color: AppColors.primary,
                    size: 28,
                    mode: BrandMarkMode.loader,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
