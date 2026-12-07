import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:quero_que_voc_desenvolva/core/service/local_notification_service.dart';

import '../../assets/app_assets.dart';
import '../../core/providers/admin_providers.dart';
import '../../core/providers/app_providers.dart';
import '../../motion/app_brand_mark.dart';
import '../../motion/app_motion.dart';
import '../../motion/app_reveal.dart';
import '../../theme/app_chrome.dart';
import '../../theme/app_colors.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    await Future<void>.delayed(AppMotion.md);
    if (!mounted) return;
    await ref.read(databaseProvider.future);
    await ref.read(settingsProvider.notifier).reload();
    await ref.read(workDaysProvider.notifier).refresh();
    if (!mounted) return;
    final settings = ref.read(settingsProvider).valueOrNull;
    final today = ref.read(todayProvider).valueOrNull;
    if (settings != null) {
      // ignore: unawaited_futures
      LocalNotificationService.instance.resync(settings, today: today);
    }
    await ref.read(sessionUserProvider.notifier).reload();
    if (!mounted) return;
    final session = ref.read(sessionUserProvider).valueOrNull;
    if (!(settings?.onboardingDone ?? false)) {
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
