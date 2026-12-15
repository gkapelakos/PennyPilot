import 'package:flutter/material.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:go_router/go_router.dart';
import 'package:pennypilot/src/presentation/screens/dashboard/overview_tab.dart';
import 'package:pennypilot/src/presentation/screens/transactions/transactions_screen.dart';
import 'package:pennypilot/src/presentation/screens/subscriptions/subscriptions_screen.dart';
import 'package:pennypilot/src/presentation/screens/insights/insights_screen.dart';
import 'package:pennypilot/src/presentation/screens/settings/settings_screen.dart';
import 'package:pennypilot/src/presentation/screens/onboarding/welcome_screen.dart';
import 'package:pennypilot/src/presentation/screens/auth/connect_email_screen.dart';
import 'package:pennypilot/src/presentation/screens/subscriptions/subscription_intelligence_dashboard.dart';
import 'package:pennypilot/src/localization/generated/app_localizations.dart';
import 'package:pennypilot/src/presentation/providers/app_state_provider.dart';

part 'navigation_provider.g.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

@riverpod
GoRouter router(RouterRef ref) {
  return GoRouter(
    initialLocation: '/',
    navigatorKey: rootNavigatorKey,
    redirect: (context, state) {
      final appState = ref.read(appStateProvider);
      final isOnboarding = state.matchedLocation == '/' ||
          state.matchedLocation == '/onboarding';

      if (appState.hasCompletedOnboarding) {
        if (isOnboarding) return '/dashboard';
      } else {
        if (!isOnboarding) return '/';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(path: '/onboarding', redirect: (_, __) => '/'),
      GoRoute(path: '/settings', builder: (_, __) => const SettingsScreen()),
      GoRoute(
          path: '/connect-email',
          builder: (_, __) => const ConnectEmailScreen()),
      GoRoute(
          path: '/intelligence',
          builder: (_, __) => const SubscriptionIntelligenceDashboard()),
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => DashboardShell(shell: shell),
        branches: [
          for (final destination in const [
            ('/dashboard', OverviewTab()),
            ('/transactions', TransactionsScreen()),
            ('/subscriptions', SubscriptionsScreen()),
            ('/insights', InsightsScreen()),
          ])
            StatefulShellBranch(routes: [
              GoRoute(path: destination.$1, builder: (_, __) => destination.$2),
            ]),
        ],
      ),
    ],
  );
}

class DashboardShell extends StatelessWidget {
  final StatefulNavigationShell shell;
  const DashboardShell({super.key, required this.shell});

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 680;
    final l = AppLocalizations.of(context)!;
    final tabs = [
      (l.homeLabel, Icons.home_outlined, Icons.home_rounded),
      (
        l.activityLabel,
        Icons.receipt_long_outlined,
        Icons.receipt_long_rounded
      ),
      (l.billsLabel, Icons.event_repeat_outlined, Icons.event_repeat_rounded),
      (l.insights, Icons.bar_chart_outlined, Icons.bar_chart_rounded),
    ];
    return Scaffold(
      body: Row(children: [
        if (wide)
          NavigationRail(
              selectedIndex: shell.currentIndex,
              onDestinationSelected: shell.goBranch,
              extended: MediaQuery.sizeOf(context).width > 940,
              scrollable: true,
              destinations: [
                for (final tab in tabs)
                  NavigationRailDestination(
                      icon: Icon(tab.$2),
                      selectedIcon: Icon(tab.$3),
                      label: Text(tab.$1)),
              ]),
        Expanded(child: shell),
      ]),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: shell.currentIndex,
              onDestinationSelected: shell.goBranch,
              destinations: [
                  for (final tab in tabs)
                    NavigationDestination(
                        icon: Icon(tab.$2),
                        selectedIcon: Icon(tab.$3),
                        label: tab.$1),
                ]),
    );
  }
}
