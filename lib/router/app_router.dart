import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/providers/admin_providers.dart';
import '../core/providers/app_providers.dart';
import '../features/admin/admin_users_screen.dart';
import '../features/auth/account_status_screen.dart';
import '../features/auth/sign_in_screen.dart';
import '../features/backup/backup_screen.dart';
import '../features/calendar/calendar_screen.dart';
import '../features/day_detail/day_detail_screen.dart';
import '../features/history/history_screen.dart';
import '../features/home/home_screen.dart';
import '../features/manual_edit/manual_edit_screen.dart';
import '../features/month_close/month_close_screen.dart';
import '../features/more/more_screen.dart';
import '../features/notifications/notifications_settings_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/privacy/privacy_screen.dart';
import '../features/punch_widget/widget_punch_screen.dart';
import '../features/reports/reports_screen.dart';
import '../features/schedule/schedule_settings_screen.dart';
import '../features/security/security_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/shell/app_shell.dart';
import '../features/simulator/exit_simulator_screen.dart';
import '../features/splash/splash_screen.dart';
import '../features/time_bank/time_bank_screen.dart';
import '../motion/app_motion.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final sessionChanges = ValueNotifier(0);
  ref.listen(sessionUserProvider, (_, _) => sessionChanges.value++);
  final router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: sessionChanges,
    redirect: (_, state) async {
      final location = state.matchedLocation;
      if (location == '/splash' ||
          location == '/sign-in' ||
          location == '/account-status') {
        return null;
      }
      final repository = await ref.read(adminRepositoryProvider.future);
      final account = repository.currentUser();
      if (account != null && !account.canUseApp) return '/account-status';
      if (location == WidgetPunchScreen.location) {
        await ref.read(settingsProvider.notifier).initialLoad;
        if (ref.read(settingsProvider).valueOrNull?.onboardingDone == false) {
          return '/onboarding?from=widget';
        }
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        pageBuilder: (context, state) =>
            AppMotion.page(state: state, child: const SplashScreen()),
      ),
      GoRoute(
        path: WidgetPunchScreen.location,
        pageBuilder: (context, state) =>
            AppMotion.page(state: state, child: const WidgetPunchScreen()),
      ),
      GoRoute(
        path: '/onboarding',
        pageBuilder: (context, state) => AppMotion.page(
          state: state,
          child: state.uri.queryParameters['from'] == 'widget'
              ? const OnboardingScreen(nextLocation: WidgetPunchScreen.location)
              : const OnboardingScreen(),
        ),
      ),
      GoRoute(
        path: '/sign-in',
        pageBuilder: (context, state) =>
            AppMotion.page(state: state, child: const SignInScreen()),
      ),
      GoRoute(
        path: '/account-status',
        pageBuilder: (context, state) =>
            AppMotion.page(state: state, child: const AccountStatusScreen()),
      ),
      GoRoute(
        path: '/admin',
        pageBuilder: (context, state) =>
            AppMotion.page(state: state, child: const AdminUsersScreen()),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                pageBuilder: (context, state) =>
                    AppMotion.page(state: state, child: const HomeScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/calendar',
                pageBuilder: (context, state) =>
                    AppMotion.page(state: state, child: const CalendarScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/history',
                pageBuilder: (context, state) =>
                    AppMotion.page(state: state, child: const HistoryScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/more',
                pageBuilder: (context, state) =>
                    AppMotion.page(state: state, child: const MoreScreen()),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/day/:date',
        pageBuilder: (context, state) => AppMotion.page(
          state: state,
          child: DayDetailScreen(dateIso: state.pathParameters['date']!),
        ),
      ),
      GoRoute(
        path: '/simulator',
        pageBuilder: (context, state) =>
            AppMotion.page(state: state, child: const ExitSimulatorScreen()),
      ),
      GoRoute(
        path: '/time-bank',
        pageBuilder: (context, state) =>
            AppMotion.page(state: state, child: const TimeBankScreen()),
      ),
      GoRoute(
        path: '/reports',
        pageBuilder: (context, state) =>
            AppMotion.page(state: state, child: const ReportsScreen()),
      ),
      GoRoute(
        path: '/settings',
        pageBuilder: (context, state) =>
            AppMotion.page(state: state, child: const SettingsScreen()),
      ),
      GoRoute(
        path: '/backup',
        pageBuilder: (context, state) =>
            AppMotion.page(state: state, child: const BackupScreen()),
      ),
      GoRoute(
        path: '/security',
        pageBuilder: (context, state) =>
            AppMotion.page(state: state, child: const SecurityScreen()),
      ),
      GoRoute(
        path: '/privacy',
        pageBuilder: (context, state) =>
            AppMotion.page(state: state, child: const PrivacyScreen()),
      ),
      GoRoute(
        path: '/month-close',
        pageBuilder: (context, state) =>
            AppMotion.page(state: state, child: const MonthCloseScreen()),
      ),
      GoRoute(
        path: '/schedule',
        pageBuilder: (context, state) =>
            AppMotion.page(state: state, child: const ScheduleSettingsScreen()),
      ),
      GoRoute(
        path: '/notifications',
        pageBuilder: (context, state) => AppMotion.page(
          state: state,
          child: const NotificationsSettingsScreen(),
        ),
      ),
      GoRoute(
        path: '/manual-edit/:date',
        pageBuilder: (context, state) => AppMotion.page(
          state: state,
          child: ManualEditScreen(dateIso: state.pathParameters['date']!),
        ),
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    sessionChanges.dispose();
  });
  return router;
});
