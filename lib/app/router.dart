import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/providers.dart';
import '../screens/dashboard_screen.dart';
import '../screens/history_screen.dart';
import '../screens/module_screen.dart';
import '../screens/modules_screen.dart';
import '../screens/onboarding_screen.dart';
import '../screens/settings_screen.dart';
import '../shell/home_shell.dart';

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    redirect: (context, state) {
      final complete = ref.read(appPreferencesProvider).onboardingComplete;
      final atOnboarding = state.matchedLocation == '/onboarding';
      if (!complete && !atOnboarding) return '/onboarding';
      if (complete && atOnboarding) return '/';
      return null;
    },
    routes: [
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => HomeShell(
          location: state.matchedLocation,
          child: child,
        ),
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => const DashboardScreen(),
          ),
          GoRoute(
            path: '/modules',
            builder: (context, state) => const ModulesScreen(),
            routes: [
              GoRoute(
                path: ':moduleId',
                builder: (context, state) => ModuleScreen(
                  moduleId: state.pathParameters['moduleId'] ?? '',
                ),
              ),
            ],
          ),
          GoRoute(
            path: '/history',
            builder: (context, state) => const HistoryScreen(),
          ),
          GoRoute(
            path: '/settings',
            builder: (context, state) => const SettingsScreen(),
          ),
        ],
      ),
    ],
  );
});
