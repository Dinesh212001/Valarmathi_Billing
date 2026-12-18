import 'package:flutter/material.dart';

/// Every URL used by the app lives here.
class AppRoutes {
  AppRoutes._();

  static const String login = '/login';
  static const String forgotPassword = '/forgot-password';

  static const String dashboard = '/dashboard';
  static const String products = '/products';
  static const String inventory = '/inventory';
  static const String customers = '/customers';
  static const String salesOrders = '/sales-orders';
  static const String quotations = '/quotations';
  static const String invoices = '/invoices';
  static const String payments = '/payments';
  static const String purchases = '/purchases';
  static const String returns = '/returns';
  static const String reports = '/reports';
  static const String settings = '/settings';
  static const String userManagement = '/user-management';
}

/// One entry of the sidebar / bottom menu.
class AppModule {
  /// Display name. It is also the permission key stored in
  /// `AppUser.allowedModules`.
  final String name;
  final String path;
  final IconData icon;

  /// Backend main-module API (GET /api<apiPath>).
  final String apiPath;

  const AppModule(this.name, this.path, this.icon, this.apiPath);
}

/// Order matters: the dashboard quick-actions open modules by this index.
const List<AppModule> kAppModules = [
  AppModule('Dashboard', AppRoutes.dashboard, Icons.dashboard_outlined, '/dashboard'),
  AppModule('Products', AppRoutes.products, Icons.chair_outlined, '/products'),
  AppModule('Inventory', AppRoutes.inventory, Icons.inventory_2_outlined, '/inventory'),
  AppModule('Customers', AppRoutes.customers, Icons.people_outline, '/customers'),
  AppModule('Sales Orders', AppRoutes.salesOrders, Icons.shopping_cart_outlined, '/sales-orders'),
  AppModule('Quotations', AppRoutes.quotations, Icons.request_quote_outlined, '/quotations'),
  AppModule('Invoices', AppRoutes.invoices, Icons.receipt_long_outlined, '/invoices'),
  AppModule('Payments', AppRoutes.payments, Icons.payments_outlined, '/payments'),
  AppModule('Purchases', AppRoutes.purchases, Icons.local_shipping_outlined, '/purchases'),
  AppModule('Returns', AppRoutes.returns, Icons.assignment_return_outlined, '/returns'),
  AppModule('Reports', AppRoutes.reports, Icons.bar_chart_outlined, '/reports'),
  AppModule('Settings', AppRoutes.settings, Icons.settings_outlined, '/settings'),
  AppModule(
    'User Management',
    AppRoutes.userManagement,
    Icons.manage_accounts_outlined,
    '/users',
  ),
];

/// Index in [kAppModules] for a URL path, or -1 when it is not a module page.
int moduleIndexForPath(String path) {
  return kAppModules.indexWhere(
    (m) => path == m.path || path.startsWith('${m.path}/'),
  );
}
