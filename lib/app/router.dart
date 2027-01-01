import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/widgets/studio_navigation.dart';
import '../screens/checkout/batch_checkout_screen.dart';
import '../screens/checkout/checkout_component_screen.dart';
import '../screens/orders/create_order_screen.dart';
import '../screens/orders/order_details_screen.dart';
import '../screens/orders/orders_screen.dart';
import '../screens/projects/create_project_screen.dart';
import '../screens/projects/project_profile_screen.dart';
import '../screens/projects/projects_hub_screen.dart';
import '../screens/scan/scan_screen.dart';
import '../screens/settings/asset_credits_screen.dart';
import '../screens/settings/asset_library_screen.dart';
import '../screens/settings/package_licenses_screen.dart';
import '../screens/settings/settings_screen.dart';
import '../screens/vault/component_details_screen.dart';
import '../screens/vault/intake_component_screen.dart';
import '../screens/vault/inventory_list_screen.dart';
import '../screens/vault/search_results_screen.dart';
import '../screens/vault/vault_explorer_screen.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();

class AppRouter {
  AppRouter._();

  static final GoRouter router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/',
    routes: [
      // Persistent Floating Capsule Navigation Shell
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return Scaffold(
            backgroundColor: Colors.transparent,
            extendBody: true,
            body: navigationShell,
            bottomNavigationBar: StudioNavigationDock(
              currentIndex: navigationShell.currentIndex,
              onTabSelected: (index) {
                navigationShell.goBranch(
                  index,
                  initialLocation: index == navigationShell.currentIndex,
                );
              },
            ),
          );
        },
        branches: [
          // Branch 0: Vault Workbench
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) => const VaultExplorerScreen(),
              ),
            ],
          ),
          // Branch 1: Projects Dashboard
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
                builder: (context, state) {
                  final loc = GoRouterState.of(context).matchedLocation;
                  return ScanScreen(isTabActive: loc == '/scan');
                },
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

      // Secondary Full-Screen Routes (Bottom Dock Hidden)
      GoRoute(
        path: '/vault/inventory',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const InventoryListScreen(),
      ),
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
      GoRoute(
        path: '/checkout/batch',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final projId = state.uri.queryParameters['projectId'] ?? '';
          return BatchCheckoutScreen(projectId: projId);
        },
      ),
      GoRoute(
        path: '/settings/credits',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const AssetCreditsScreen(),
      ),
      GoRoute(
        path: '/settings/assets',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const AssetLibraryScreen(),
      ),
      GoRoute(
        path: '/settings/licenses',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const PackageLicensesScreen(),
      ),
      GoRoute(
        path: '/orders',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => OrdersScreen(
          filterComponentId: state.uri.queryParameters['componentId'],
        ),
      ),
      GoRoute(
        path: '/orders/new',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => CreateOrderScreen(
          initialComponentId: state.uri.queryParameters['componentId'],
          initialOffline: state.uri.queryParameters['offline'] == '1',
        ),
      ),
      GoRoute(
        path: '/orders/:id',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => OrderDetailsScreen(
          orderId: state.pathParameters['id']!,
        ),
      ),
    ],
  );
}
