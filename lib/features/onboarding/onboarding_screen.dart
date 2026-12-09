import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../assets/app_assets.dart';
import '../../core/domain/models.dart';
import '../../core/providers/app_providers.dart';
import '../../motion/app_motion.dart';
import '../../motion/app_reveal.dart';
import '../../theme/app_chrome.dart';
import '../../theme/app_colors.dart';
import '../../ui/outlined_tile.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, this.nextLocation = '/home'});

  final String nextLocation;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _page = PageController();
  final _nameCtrl = TextEditingController();
  int _index = 0;
  bool _notifications = true;

  @override
  void dispose() {
    _page.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _finish({bool skip = false}) async {
    final current =
        ref.read(settingsProvider).valueOrNull ??
        UserSettings(schedules: UserSettings.defaultSchedules());
    final name = skip ? current.displayName : _nameCtrl.text.trim();
    await ref
        .read(settingsProvider.notifier)
        .save(
          current.copyWith(
            displayName: name.isEmpty ? 'Você' : name,
            onboardingDone: true,
            notificationsEnabled: _notifications,
            schedules: current.schedules.isEmpty
                ? UserSettings.defaultSchedules()
                : current.schedules,
          ),
        );
    await ref.read(workDaysProvider.notifier).ensureToday();
    if (!mounted) return;
    context.go(widget.nextLocation);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return ChromeScope(
      top: colors.background,
      bottom: colors.background,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => _finish(skip: true),
                  child: const Text('Pular'),
                ),
              ),
              Expanded(
                child: PageView(
                  controller: _page,
                  onPageChanged: (i) => setState(() => _index = i),
                  children: [
                    _ScenePage(
                      image: AppAssets.onboarding1,
                      title: 'Seu ponto em um toque',
                      body:
                          'Registre entrada, intervalo e saída. Os cálculos de jornada e banco ficam no aparelho.',
                      child: OutlinedTile(
                        color: AppColors.primarySoft,
                        borderColor: AppColors.primary,
                        child: Text(
                          'Registrar entrada',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                color: AppColors.primaryDark,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                    ),
                    _ScenePage(
                      image: AppAssets.onboarding2,
                      title: 'Como é a sua jornada?',
                      body:
                          'Padrão: seg–qui 8h48, sexta 8h. Você pode ajustar depois em Configurações.',
                      child: OutlinedTile(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Seu nome',
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _nameCtrl,
                              textCapitalization: TextCapitalization.words,
                              decoration: const InputDecoration(
                                hintText: 'Ex.: Shelly',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    _ScenePage(
                      image: AppAssets.onboarding3,
                      title: 'Lembretes locais',
                      body:
                          'Avisos só no seu celular — sem conta e sem nuvem. Você pode mudar a qualquer momento.',
                      child: OutlinedTile(
                        child: SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Ativar lembretes de ponto'),
                          value: _notifications,
                          activeThumbColor: AppColors.primary,
                          onChanged: (v) => setState(() => _notifications = v),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(3, (i) {
                        final on = i == _index;
                        return AnimatedContainer(
                          duration: AppMotion.sm,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: on ? 18 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: on ? AppColors.primary : colors.line,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () {
                        if (_index < 2) {
                          _page.nextPage(
                            duration: AppMotion.md,
                            curve: AppMotion.out,
                          );
                        } else {
                          _finish();
                        }
                      },
                      child: Text(_index < 2 ? 'Continuar' : 'Começar a usar'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScenePage extends StatelessWidget {
  const _ScenePage({
    required this.image,
    required this.title,
    required this.body,
    required this.child,
  });

  final String image;
  final String title;
  final String body;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 5,
            child: AppReveal(
              index: 0,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(image, fit: BoxFit.cover),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.05),
                            Colors.black.withValues(alpha: 0.45),
                          ],
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment.bottomLeft,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: child,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          AppReveal(
            index: 1,
            child: Text(
              title,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
          const SizedBox(height: 8),
          AppReveal(
            index: 2,
            child: Text(
              body,
              style: Theme.of(
                context,
              ).textTheme.bodyLarge?.copyWith(color: colors.muted, height: 1.4),
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}
