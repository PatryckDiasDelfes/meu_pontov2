import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/providers/app_providers.dart';
import 'features/punch_widget/punch_widget_sync.dart';
import 'features/security/app_lock.dart';
import 'motion/app_motion.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  AppMotion.personality = MotionPersonality.balanced;
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(AppTheme.systemUi);
  runApp(const ProviderScope(child: FlutterGoApp()));
}

class FlutterGoApp extends ConsumerWidget {
  const FlutterGoApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(punchWidgetSyncProvider);
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);
    return MaterialApp.router(
      title: 'Meu Ponto',
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      routerConfig: router,
      debugShowCheckedModeBanner: false,
      locale: const Locale('pt', 'BR'),
      builder: (context, child) =>
          AppTheme.withSystemUi(context, AppLock(child: child!)),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('pt', 'BR'), Locale('en'), Locale('es')],
    );
  }
}
