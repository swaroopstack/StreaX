import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/community/community_screen.dart';
import '../features/plans/plans_screen.dart';
import '../features/progress/progress_screen.dart';
import '../features/quests/quests_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/today/today_screen.dart';
import 'app_shell.dart';

/// Route table. Each bottom-bar destination is its own branch, so switching
/// tabs preserves scroll position and navigation state.
RouterConfig<Object> buildRouter({required bool previewMode}) {
  final rootNavigatorKey = GlobalKey<NavigatorState>();

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: TodayScreen.path,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => AppShell(
          navigationShell: navigationShell,
          previewMode: previewMode,
        ),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: TodayScreen.path,
                builder: (context, state) => const TodayScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: QuestsScreen.path,
                builder: (context, state) => const QuestsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: ProgressScreen.path,
                builder: (context, state) => const ProgressScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: PlansScreen.path,
                builder: (context, state) => const PlansScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: CommunityScreen.path,
                builder: (context, state) => const CommunityScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: SettingsScreen.path,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const SettingsScreen(),
      ),
    ],
  );
}
