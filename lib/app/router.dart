import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../screens/checkout/checkout_component_screen.dart';
import '../screens/projects/create_project_screen.dart';
import '../screens/projects/project_profile_screen.dart';
import '../screens/projects/projects_hub_screen.dart';
import '../screens/scan/scan_screen.dart';
import '../screens/settings/settings_screen.dart';
import '../screens/vault/component_details_screen.dart';
import '../screens/vault/intake_component_screen.dart';
import '../screens/vault/search_results_screen.dart';
import '../screens/vault/vault_explorer_screen.dart';
import '../widgets/glass_bottom_nav.dart';
import '../widgets/quick_add_sheet.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();

class AppRouter {
  AppRouter._();

  static final GoRouter router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/',
    routes: [
      // Persistent Bottom Navigation Shell
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return Scaffold(
            backgroundColor: Colors.transparent,
            extendBody: true,
            body: navigationShell,
            bottomNavigationBar: GlassBottomNav(
              currentIndex: navigationShell.currentIndex,
              onTabSelected: (index) {
                navigationShell.goBranch(
                  index,
                  initialLocation: index == navigationShell.currentIndex,
                );
              },
              onAddPressed: () {
                QuickAddSheet.show(
                  context,
                  onAddComponent: () => context.push('/component/new'),
                  onAddProject: () => context.push('/project/new'),
                );
              },
            ),
          );
        },
        branches: [
          // Branch 0: Vault Explorer
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) => const VaultExplorerScreen(),
              ),
            ],
          ),
          // Branch 1: Projects Hub
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/projects',
                builder: (context, state) => const ProjectsHubScreen(),
              ),
            ],
          ),
          // Branch 2: Barcode / QR Scan
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/scan',
                builder: (context, state) => const ScanScreen(),
              ),
            ],
          ),
          // Branch 3: Settings
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                builder: (context, state) => const SettingsScreen(),
              ),
            ],
          ),
        ],
      ),

      // Pushed / Full-screen Routes (Bottom Navigation Hidden)
      GoRoute(
        path: '/search',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final query = state.uri.queryParameters['q'] ?? '';
          return SearchResultsScreen(initialQuery: query);
        },
      ),
      GoRoute(
        path: '/component/new',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final sku = state.uri.queryParameters['sku'];
          return IntakeComponentScreen(initialSku: sku);
        },
      ),
      GoRoute(
        path: '/component/:id',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final compId = state.pathParameters['id']!;
          return ComponentDetailsScreen(componentId: compId);
        },
      ),
      GoRoute(
        path: '/component/:id/edit',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final compId = state.pathParameters['id']!;
          return IntakeComponentScreen(editComponentId: compId);
        },
      ),
      GoRoute(
        path: '/project/new',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const CreateProjectScreen(),
      ),
      GoRoute(
        path: '/project/:id',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final projId = state.pathParameters['id']!;
          return ProjectProfileScreen(projectId: projId);
        },
      ),
      GoRoute(
        path: '/project/:id/edit',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final projId = state.pathParameters['id']!;
          return CreateProjectScreen(editProjectId: projId);
        },
      ),
      GoRoute(
        path: '/checkout',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final compId = state.uri.queryParameters['componentId'];
          final projId = state.uri.queryParameters['projectId'];
          return CheckoutComponentScreen(
            initialComponentId: compId,
            initialProjectId: projId,
          );
        },
      ),
    ],
  );
}

