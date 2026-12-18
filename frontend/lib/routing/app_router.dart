import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../models/auth/app_user.dart';
import '../models/auth/auth_session.dart';
import '../models/reports/report_models.dart';
import '../screens/auth/forgot_password_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/customers/customers_screen.dart';
import '../screens/dashboard/dashboard_screen.dart';
import '../screens/inventory/inventory_screen.dart';
import '../screens/invoices/invoices_screen.dart';
import '../screens/payments/payments_screen.dart';
import '../screens/products/products_screen.dart';
import '../screens/purchases/purchases_screen.dart';
import '../screens/quotations/quotations_screen.dart';
import '../screens/reports/reports_screen.dart';
import '../screens/returns/returns_screen.dart';
import '../screens/sales_orders/sales_orders_screen.dart';
import '../screens/settings/settings_screen.dart';
import '../screens/user_management/user_management_screen.dart';
import 'app_modules.dart';
import 'app_shell.dart';

/// Maps the logged-in user to the role understood by the Reports module.
ReportRole reportRoleFor(AppUser user) {
  switch (user.role) {
    case UserRole.billingStaff:
      return ReportRole.billingStaff;
    case UserRole.owner:
    case UserRole.subAdmin:
      return ReportRole.owner;
  }
}

/// Builds the app's GoRouter.
///
/// - `/login` and `/forgot-password` are public.
/// - Module pages require a logged-in user with the matching permission.
/// - The AuthSession refreshListenable reruns redirects after login/logout.
GoRouter createAppRouter({
  required AuthSession session,
  required void Function(bool darkMode, int colorIndex) onAppearanceChanged,
}) {
  return GoRouter(
    initialLocation: AppRoutes.login,
    refreshListenable: session,
    redirect: (context, state) {
      final path = state.uri.path;
      final isPublicPage =
          path == AppRoutes.login || path == AppRoutes.forgotPassword;
      final user = session.user;

      // Not logged in: allow only public pages.
      if (user == null) {
        return isPublicPage ? null : AppRoutes.login;
      }

      // Already logged in: skip the login page.
      if (path == AppRoutes.login || path == '/') {
        return AppRoutes.dashboard;
      }

      // Redirect users who do not have permission for the requested module.
      final moduleIndex = moduleIndexForPath(path);
      if (moduleIndex != -1 &&
          !user.canAccess(kAppModules[moduleIndex].name)) {
        return AppRoutes.dashboard;
      }

      return null;
    },
    errorBuilder: (context, state) => Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.search_off, size: 56),
            const SizedBox(height: 12),
            Text('Page not found: ${state.uri.path}'),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () => context.go(AppRoutes.dashboard),
              child: const Text('Go to Dashboard'),
            ),
          ],
        ),
      ),
    ),
    routes: [
      GoRoute(
        path: '/',
        redirect: (context, state) =>
            session.isLoggedIn ? AppRoutes.dashboard : AppRoutes.login,
      ),

      // ---------- Public pages ----------
      GoRoute(
        path: AppRoutes.login,
        name: 'login',
        builder: (context, state) => LoginScreen(
          // The router redirect moves a logged-in user to the dashboard.
          onLoginSuccess: session.login,
        ),
      ),
      GoRoute(
        path: AppRoutes.forgotPassword,
        name: 'forgot-password',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),

      // ---------- Module pages (inside the app shell) ----------
      ...List.generate(kAppModules.length, (index) {
        final module = kAppModules[index];

        return GoRoute(
          path: module.path,
          name: module.name,
          pageBuilder: (context, state) => NoTransitionPage<void>(
            key: state.pageKey,
            child: AppShell(
              session: session,
              moduleIndex: index,
              child: ModuleAccessGate(
                session: session,
                module: module,
                child: _screenFor(
                  module.name,
                  context,
                  session,
                  onAppearanceChanged,
                ),
              ),
            ),
          ),
        );
      }),
    ],
  );
}

Widget _screenFor(
  String moduleName,
  BuildContext context,
  AuthSession session,
  void Function(bool darkMode, int colorIndex) onAppearanceChanged,
) {
  switch (moduleName) {
    case 'Dashboard':
      return Builder(
        builder: (pageContext) => DashboardContent(
          key: ValueKey(
            session.isOverall ? 'all' : session.selectedAccount?.id,
          ),
          onNavigate: (index) => openModule(pageContext, session, index),
        ),
      );

    case 'Products':
      return ProductsScreen(
        businessAccounts: session.user?.accounts ?? const [],
      );

    case 'Inventory':
      return InventoryScreen(
        businessAccounts: session.user?.accounts ?? const [],
      );

    case 'Customers':
      return CustomersScreen(currentUser: session.user!);

    case 'Sales Orders':
      return SalesOrdersScreen(currentUser: session.user!);

    case 'Quotations':
      return QuotationsScreen(
        currentUser: session.user!,
        lockedAccount:
            session.isOverall ? null : session.selectedAccount?.name,
      );

    case 'Invoices':
      return InvoicesScreen(
        currentUser: session.user!,
        lockedAccount:
            session.isOverall ? null : session.selectedAccount?.name,
      );

    case 'Payments':
      return const PaymentsScreen();

    case 'Purchases':
      return const PurchasesScreen();

    case 'Returns':
      return const ReturnsScreen();

    case 'Reports':
      return ReportsScreen(role: reportRoleFor(session.user!));

    case 'Settings':
      return SettingsScreen(
        onAppearanceChanged: onAppearanceChanged,
      );

    case 'User Management':
      return UserManagementScreen(currentUser: session.user!);

    default:
      return const SizedBox.shrink();
  }
}
