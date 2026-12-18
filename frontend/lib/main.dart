import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'models/auth/auth_session.dart';
import 'models/auth/app_user.dart';
import 'models/reports/report_models.dart';
import 'routing/app_router.dart';
import 'core/network/api_client.dart';
import 'screens/auth/login_screen.dart';
import 'screens/products/products_screen.dart';
import 'screens/inventory/inventory_screen.dart';
import 'screens/sales_orders/sales_orders_screen.dart';
import 'screens/quotations/quotations_screen.dart';
import 'screens/invoices/invoices_screen.dart';
import 'screens/payments/payments_screen.dart';
import 'screens/customers/customers_screen.dart';
import 'screens/purchases/purchases_screen.dart';
import 'screens/reports/reports_screen.dart';
import 'screens/settings/settings_screen.dart';
import 'screens/dashboard/dashboard_screen.dart';
import 'screens/returns/returns_screen.dart';
import 'screens/user_management/user_management_screen.dart';
import 'screens/invoices/invoice_settings_screen.dart';

void main() {
  runApp(const ValarmathiIndustriesApp());
}

class ValarmathiIndustriesApp extends StatefulWidget {
  const ValarmathiIndustriesApp({super.key});

  @override
  State<ValarmathiIndustriesApp> createState() =>
      _ValarmathiIndustriesAppState();
}

class _ValarmathiIndustriesAppState extends State<ValarmathiIndustriesApp> {
  static const String _settingsKey = 'valarmathi_settings_v1';
  bool _darkMode = false;
  int _themeColorIndex = 0;

  static const List<Color> _accentColors = [
    Color(0xFF1C2226), // Charcoal
    Color(0xFF1476B5), // Blue
    Color(0xFFA3FF00), // Lime Green
    Color(0xFF455A64), // Slate
    Color(0xFF2E7D32), // Forest Green
  ];

  late final AuthSession _session;
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    // The router is created once (not inside build) so navigation state
    // is not lost when the theme changes.
    _session = AuthSession();
    _router = createAppRouter(
      session: _session,
      onAppearanceChanged: _updateAppearance,
    );
    _loadAppearance();
    // Browser refresh / app restart: the refresh cookie keeps the user logged in.
    _session.restore();
  }

  @override
  void dispose() {
    _router.dispose();
    _session.dispose();
    super.dispose();
  }

  Future<void> _loadAppearance() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_settingsKey);
    if (raw == null) return;
    try {
      final settings = jsonDecode(raw) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _darkMode = settings['darkMode'] == true;
        _themeColorIndex = ((settings['selectedThemeColor'] as int? ?? 0).clamp(
          0,
          _accentColors.length - 1,
        )).toInt();
      });
    } catch (_) {}
  }

  Future<void> _updateAppearance(bool darkMode, int colorIndex) async {
    setState(() {
      _darkMode = darkMode;
      _themeColorIndex = colorIndex.clamp(0, _accentColors.length - 1);
    });
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_settingsKey);
    Map<String, dynamic> settings = {};
    if (raw != null) {
      try {
        settings = jsonDecode(raw) as Map<String, dynamic>;
      } catch (_) {}
    }
    settings['darkMode'] = _darkMode;
    settings['selectedThemeColor'] = _themeColorIndex;
    await prefs.setString(_settingsKey, jsonEncode(settings));
  }

  ThemeData _buildLightTheme() {
    final base = AppTheme.lightTheme;
    final accent = _accentColors[_themeColorIndex];
    return base.copyWith(
      colorScheme: base.colorScheme.copyWith(
        primary: accent,
        secondary: accent,
      ),
      appBarTheme: base.appBarTheme.copyWith(backgroundColor: accent),
      floatingActionButtonTheme: base.floatingActionButtonTheme.copyWith(
        backgroundColor: accent,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(backgroundColor: accent),
      ),
    );
  }

  ThemeData _buildDarkTheme() {
    final accent = _accentColors[_themeColorIndex];
    return ThemeData.dark().copyWith(
      colorScheme: ColorScheme.dark(primary: accent, secondary: accent),
      scaffoldBackgroundColor: const Color(0xFF121619),
      appBarTheme: AppBarTheme(
        backgroundColor: const Color(0xFF1C2226),
        foregroundColor: Colors.white,
      ),
      cardColor: const Color(0xFF20272B),
      dividerColor: Colors.white12,
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: Colors.white,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: accent,
      ),
    );
  }

  // Legacy login/dashboard navigation helpers retained from the second file.
  // The active application navigation is managed by GoRouter below.
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  Widget _buildLogin() {
    return LoginScreen(onLoginSuccess: _openDashboard);
  }

  void _openDashboard(AppUser user) {
    _navigatorKey.currentState?.pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => DashboardScreen(
          user: user,
          onLogout: _logout,
          onAppearanceChanged: _updateAppearance,
        ),
      ),
    );
  }

  void _logout() {
    _navigatorKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => _buildLogin()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Valarmathi Industries',
      debugShowCheckedModeBanner: false,
      theme: _buildLightTheme(),
      darkTheme: _buildDarkTheme(),
      themeMode: _darkMode ? ThemeMode.dark : ThemeMode.light,
      routerConfig: _router,
      // While the saved login is being checked show a loader (no login-page flash).
      builder: (context, child) => ListenableBuilder(
        listenable: _session,
        builder: (context, _) => _session.isRestoring
            ? const Scaffold(body: Center(child: CircularProgressIndicator()))
            : (child ?? const SizedBox.shrink()),
      ),
    );
  }
}


// =====================================================
// REPORT ROLE MAPPING
// =====================================================

ReportRole reportRoleFor(AppUser user) {
  switch (user.role) {
    case UserRole.billingStaff:
      return ReportRole.billingStaff;

    case UserRole.owner:
    case UserRole.subAdmin:
      return ReportRole.owner;
  }
}

// =====================================================
// MAIN DASHBOARD
// =====================================================

class DashboardScreen extends StatefulWidget {
  final AppUser user;
  final VoidCallback onLogout;
  final void Function(bool darkMode, int colorIndex)? onAppearanceChanged;

  const DashboardScreen({
    super.key,
    required this.user,
    required this.onLogout,
    this.onAppearanceChanged,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int selectedIndex = 0;

  // LOW STOCK COUNT
  int lowStockCount = 0;

  // BUSINESS ACCOUNT SELECTION. '__all__' means all permitted accounts.
  String selectedBusinessAccountKey = '__all__';

  // ROLE-BASED MENU ACCESS
  List<int> get _visibleIndices => [
    for (int i = 0; i < menuItems.length; i++)
      if (widget.user.canAccess(menuItems[i]) ||
          (menuItems[i] == 'Invoice Settings' &&
              widget.user.canAccess('Invoices')))
        i,
  ];

  @override
  void initState() {
    super.initState();
    _loadSavedOutOfStockCount();
  }

  // LOAD SAVED LOW STOCK COUNT
  Future<void> _loadSavedOutOfStockCount() async {
    final count = await InventoryScreen.getSavedOutOfStockCount();

    if (!mounted) return;

    setState(() {
      lowStockCount = count;
    });
  }

  // UPDATE LOW STOCK COUNT
  void _updateLowStockCount(int count) {
    if (!mounted) return;

    setState(() {
      lowStockCount = count;
    });
  }

  // CHECK MENU ACCESS BEFORE NAVIGATION
  void _selectMenu(int index) {
    if (!_visibleIndices.contains(index)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${menuItems[index]} is not available for your role'),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    setState(() {
      selectedIndex = index;
    });
  }

  // GLOBAL HEADER SEARCH: find a module and open it.
  void _handleGlobalSearch(String query) {
    final value = query.trim().toLowerCase();
    if (value.isEmpty) return;

    const aliases = <String, List<String>>{
      'Dashboard': ['home', 'overview', 'business pulse'],
      'Products': ['product', 'items', 'furniture', 'catalogue', 'catalog'],
      'Inventory': ['stock', 'low stock', 'warehouse'],
      'Customers': ['customer', 'dealer', 'client', 'party'],
      'Sales Orders': ['sales order', 'order', 'orders'],
      'Quotations': ['quotation', 'quote', 'estimate'],
      'Invoices': ['invoice', 'bill', 'billing'],
      'Payments': ['payment', 'receipt', 'outstanding', 'due'],
      'Purchases': ['purchase', 'supplier', 'vendor'],
      'Returns': ['return', 'refund'],
      'Reports': ['report', 'analytics', 'summary'],
      'Settings': ['setting', 'appearance', 'preferences'],
      'User Management': ['user', 'staff', 'employee', 'access'],
      'Invoice Settings': ['invoice settings', 'pdf settings', 'invoice format'],
    };

    for (int i = 0; i < menuItems.length; i++) {
      final module = menuItems[i].toLowerCase();
      final terms = aliases[menuItems[i]] ?? const <String>[];
      if (module == value ||
          module.contains(value) ||
          value.contains(module) ||
          terms.any((term) => term == value || term.contains(value) || value.contains(term))) {
        _selectMenu(i);
        return;
      }
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('No module found for "$query". Try Products, Customers, Invoices or Inventory.'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  // CHANGE BUSINESS ACCOUNT
  void _changeBusinessAccount(String accountKey) {
    final accountId = accountKey == '__all__' ? null : int.tryParse(accountKey);
    setState(() {
      selectedBusinessAccountKey = accountKey;
      ApiClient.instance.businessAccountId = accountId;
    });

    var selectedName = 'All Business Accounts';
    if (accountId != null) {
      for (final account in widget.user.businessAccounts) {
        if (account.id == accountId) {
          selectedName = account.displayName;
          break;
        }
      }
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Switched to $selectedName'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  final List<String> menuItems = [
    'Dashboard',
    'Products',
    'Inventory',
    'Customers',
    'Sales Orders',
    'Quotations',
    'Invoices',
    'Payments',
    'Purchases',
    'Returns',
    'Reports',
    'Settings',
    'User Management',
    'Invoice Settings',
  ];

  final List<IconData> menuIcons = [
    Icons.dashboard_outlined,
    Icons.chair_outlined,
    Icons.inventory_2_outlined,
    Icons.people_outline,
    Icons.shopping_cart_outlined,
    Icons.request_quote_outlined,
    Icons.receipt_long_outlined,
    Icons.payments_outlined,
    Icons.local_shipping_outlined,
    Icons.assignment_return_outlined,
    Icons.bar_chart_outlined,
    Icons.settings_outlined,
    Icons.manage_accounts_outlined,
    Icons.picture_as_pdf_outlined,
  ];

  // SELECTED SCREEN
  Widget _getSelectedScreen() {
    switch (selectedIndex) {
      case 0:
        return DashboardContent(onNavigate: _selectMenu);

      case 1:
        return const ProductsScreen();

      case 2:
        return InventoryScreen(onLowStockChanged: _updateLowStockCount);

      case 3:
        return CustomersScreen(currentUser: widget.user);

      case 4:
        return SalesOrdersScreen(currentUser: widget.user);

      case 5:
        return QuotationsScreen(currentUser: widget.user);

      case 6:
        return InvoicesScreen(currentUser: widget.user);

      case 7:
        return const PaymentsScreen();

      case 8:
        return const PurchasesScreen();

      case 9:
        return const ReturnsScreen();

      case 10:
        return ReportsScreen(role: reportRoleFor(widget.user));

      case 11:
        return SettingsScreen(onAppearanceChanged: widget.onAppearanceChanged);

      case 12:
        return UserManagementScreen(currentUser: widget.user);

      case 13:
        return const InvoiceSettingsScreen();

      default:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;

    // MOBILE LAYOUT
    if (screenWidth < 800) {
      return Scaffold(
        body: MobileLayout(
          selectedIndex: selectedIndex,
          onMenuSelected: _selectMenu,
          menuItems: menuItems,
          menuIcons: menuIcons,
          lowStockCount: lowStockCount,
          onAppearanceChanged: widget.onAppearanceChanged,
          visibleIndices: _visibleIndices,
          user: widget.user,
          selectedBusinessAccountKey: selectedBusinessAccountKey,
          onBusinessAccountChanged: _changeBusinessAccount,
          onLogout: widget.onLogout,
          onLowStockChanged: _updateLowStockCount,
        ),
      );
    }

    // DESKTOP LAYOUT
    return Scaffold(
      body: Row(
        children: [
          AppSidebar(
            selectedIndex: selectedIndex,
            menuItems: menuItems,
            menuIcons: menuIcons,
            visibleIndices: _visibleIndices,
            lowStockCount: lowStockCount,
            onMenuSelected: _selectMenu,
          ),

          Expanded(
            child: Column(
              children: [
                AppHeader(
                  user: widget.user,
                  selectedBusinessAccountKey: selectedBusinessAccountKey,
                  onBusinessAccountChanged: _changeBusinessAccount,
                  onLogout: widget.onLogout,
                  onSearchSelect: _handleGlobalSearch,
                  onBackToDashboard: () => _selectMenu(0),
                  showBackButton: selectedIndex != 0,
                ),

                Expanded(child: _getSelectedScreen()),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// =====================================================
// SIDEBAR
// =====================================================

class AppSidebar extends StatelessWidget {
  final int selectedIndex;
  final List<String> menuItems;
  final List<IconData> menuIcons;
  final Function(int) onMenuSelected;

  final List<int>? visibleIndices;
  final double width;

  // LOW STOCK COUNT
  final int lowStockCount;

  const AppSidebar({
    super.key,
    required this.selectedIndex,
    required this.menuItems,
    required this.menuIcons,
    required this.onMenuSelected,
    required this.lowStockCount,
    this.visibleIndices,
    this.width = 260,
  });

  static const Color _navyTop = Color(0xFF082F52);
  static const Color _navyBottom = Color(0xFF052541);
  static const Color _lime = Color(0xFF7DDB22);
  static const Color _active = Color(0xFF174E50);

  @override
  Widget build(BuildContext context) {
    final indices =
        visibleIndices ?? List<int>.generate(menuItems.length, (i) => i);

    final sidebarHeight = MediaQuery.of(context).size.height;
    final compactSidebar = sidebarHeight < 850;

    final footerHeight = (sidebarHeight * 0.20).clamp(125.0, 175.0).toDouble();

    final menuItemHeight = compactSidebar ? 32.0 : 35.0;
    final menuItemGap = compactSidebar ? 2.0 : 3.0;

    return Container(
      width: width,
      clipBehavior: Clip.hardEdge,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_navyTop, _navyBottom],
        ),
      ),
      child: Column(
        children: [
          SizedBox(height: compactSidebar ? 16 : 20),

          // COMPANY LOGO
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Image.asset(
                  'assets/images/valarmathi_industries_logo.png',
                  width: 65,
                  height: 48,
                  fit: BoxFit.contain,
                ),

                const SizedBox(width: 8),

                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Valarmathi',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Color(0xFF2D9BE8),
                          fontFamily: 'Georgia',
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      SizedBox(height: 2),

                      Text(
                        'INDUSTRIES',
                        maxLines: 1,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.7,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          SizedBox(height: compactSidebar ? 14 : 22),

          // NAVIGATION MENU
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 9),
              itemCount: indices.length,
              itemBuilder: (context, listIndex) {
                final index = indices[listIndex];
                final isSelected = selectedIndex == index;

                return Padding(
                  padding: EdgeInsets.only(bottom: menuItemGap),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(13),
                      onTap: () => onMenuSelected(index),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        height: menuItemHeight,
                        padding: EdgeInsets.symmetric(
                          horizontal: compactSidebar ? 11 : 12,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected ? _active : Colors.transparent,
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(
                            color: isSelected
                                ? _lime.withOpacity(0.62)
                                : Colors.transparent,
                            width: 1.1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              menuIcons[index],
                              size: compactSidebar ? 18 : 20,
                              color: isSelected
                                  ? _lime
                                  : const Color(0xFFD5E2EF),
                            ),

                            SizedBox(width: compactSidebar ? 10 : 12),

                            Expanded(
                              child: Text(
                                menuItems[index],
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: isSelected
                                      ? Colors.white
                                      : const Color(0xFFD5E2EF),
                                  fontSize: compactSidebar ? 12.5 : 14,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ),

                            // LOW STOCK RED INDICATOR
                            if (index == 2 && lowStockCount > 0) ...[
                              const SizedBox(width: 8),

                              Container(
                                width: 9,
                                height: 9,
                                decoration: const BoxDecoration(
                                  color: Colors.red,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // SIDEBAR FOOTER IMAGE
          SizedBox(
            width: double.infinity,
            height: footerHeight,
            child: ClipRect(
              child: Image.asset(
                'assets/images/sidebar_furniture_footer.png',
                width: double.infinity,
                height: footerHeight,
                fit: BoxFit.fill,
                alignment: Alignment.bottomCenter,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    padding: const EdgeInsets.all(12),
                    alignment: Alignment.bottomCenter,
                    child: const Text(
                      'Crafting Quality.\nBuilding Comfort.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =====================================================
// HEADER
// =====================================================

class AppHeader extends StatelessWidget {
  final AppUser user;
  final String selectedBusinessAccountKey;
  final ValueChanged<String> onBusinessAccountChanged;
  final VoidCallback onLogout;
  final ValueChanged<String> onSearchSelect;
  final VoidCallback onBackToDashboard;
  final bool showBackButton;

  const AppHeader({
    super.key,
    required this.user,
    required this.selectedBusinessAccountKey,
    required this.onBusinessAccountChanged,
    required this.onLogout,
    required this.onSearchSelect,
    required this.onBackToDashboard,
    required this.showBackButton,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;

    return Container(
      height: 75,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          if (showBackButton) ...[
            IconButton(
              tooltip: 'Back to Dashboard',
              onPressed: onBackToDashboard,
              icon: const Icon(Icons.arrow_back, color: Color(0xFF123D68)),
            ),
            const SizedBox(width: 8),
          ],
          const Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Welcome back!',
                  style: TextStyle(
                    color: Color(0xFF123D68),
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                Text(
                  'Manage your furniture business',
                  style: TextStyle(color: Color(0xFF657F9B), fontSize: 13),
                ),
              ],
            ),
          ),

          // BUSINESS ACCOUNT SELECTOR
          Container(
            constraints: const BoxConstraints(maxWidth: 270),
            height: 43,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFFAFCFF),
              border: Border.all(color: const Color(0xFFDCE7F2)),
              borderRadius: BorderRadius.circular(13),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: selectedBusinessAccountKey,
                icon: const Icon(Icons.keyboard_arrow_down, size: 18),
                borderRadius: BorderRadius.circular(12),
                isExpanded: true,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
                selectedItemBuilder: (context) => [
                  for (final label in [
                    'All Business Accounts',
                    ...user.businessAccounts.map((account) => account.displayName.trim().toUpperCase()),
                  ])
                    Row(
                      children: [
                        const Icon(Icons.store_outlined, size: 16),
                        const SizedBox(width: 6),
                        Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis)),
                      ],
                    ),
                ],
                items: [
                  const DropdownMenuItem<String>(
                    value: '__all__',
                    child: Text('All Business Accounts'),
                  ),
                  for (final account in user.businessAccounts)
                    DropdownMenuItem<String>(
                      value: account.id.toString(),
                      child: Text(account.displayName.trim().toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) onBusinessAccountChanged(value);
                },
              ),
            ),
          ),

          const SizedBox(width: 15),

          // GLOBAL SEARCH - suggestions open matching application modules.
          if (screenWidth >= 1050)
            SizedBox(
              width: screenWidth >= 1350 ? 245 : 190,
              height: 43,
              child: Autocomplete<String>(
                optionsBuilder: (textEditingValue) {
                  final query = textEditingValue.text.trim().toLowerCase();
                  if (query.isEmpty) return const Iterable<String>.empty();
                  const searchOptions = <String>[
                    'Dashboard', 'Products', 'Inventory', 'Customers',
                    'Sales Orders', 'Quotations', 'Invoices', 'Payments',
                    'Purchases', 'Returns', 'Reports', 'Settings',
                    'User Management', 'Invoice Settings',
                  ];
                  const aliases = <String, List<String>>{
                    'Dashboard': ['home', 'overview'],
                    'Products': ['items', 'furniture', 'catalogue'],
                    'Inventory': ['stock', 'low stock'],
                    'Customers': ['dealers', 'clients'],
                    'Sales Orders': ['orders'],
                    'Quotations': ['quotes', 'estimates'],
                    'Invoices': ['bills', 'billing'],
                    'Payments': ['receipts', 'outstanding', 'due'],
                    'Purchases': ['suppliers', 'vendors'],
                    'Returns': ['refunds'],
                    'Reports': ['analytics', 'summary'],
                    'Settings': ['preferences'],
                    'User Management': ['staff', 'employees', 'access'],
                    'Invoice Settings': ['pdf settings', 'invoice format'],
                  };
                  return searchOptions.where((option) =>
                    option.toLowerCase().contains(query) ||
                    (aliases[option] ?? const <String>[]).any(
                      (alias) => alias.contains(query),
                    ),
                  );
                },
                onSelected: (value) {
                  onSearchSelect(value);
                },
                fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
                  return TextField(
                    controller: controller,
                    focusNode: focusNode,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (value) {
                      onSearchSelect(value);
                      controller.clear();
                    },
                    decoration: InputDecoration(
                      hintText: 'Search modules...',
                      prefixIcon: const Icon(Icons.search, color: Color(0xFF164D80), size: 22),
                      suffixIcon: IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.close, size: 17),
                        onPressed: () => controller.clear(),
                      ),
                      filled: true,
                      fillColor: const Color(0xFFFAFCFF),
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(13),
                        borderSide: const BorderSide(color: Color(0xFFDCE7F2)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(13),
                        borderSide: const BorderSide(color: Color(0xFFDCE7F2)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(13),
                        borderSide: const BorderSide(color: Color(0xFF0759A5), width: 1.4),
                      ),
                    ),
                  );
                },
                optionsViewBuilder: (context, onSelected, options) {
                  return Align(
                    alignment: Alignment.topLeft,
                    child: Material(
                      elevation: 6,
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 280, maxWidth: 280),
                        child: ListView(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          shrinkWrap: true,
                          children: options.map((option) => ListTile(
                            dense: true,
                            leading: const Icon(Icons.search, size: 18, color: Color(0xFF164D80)),
                            title: Text(option),
                            onTap: () => onSelected(option),
                          )).toList(),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

          const SizedBox(width: 15),

          // PROFILE
          CircleAvatar(
            backgroundColor: const Color(0xFF0759A5),
            child: Text(
              user.initials,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),

          const SizedBox(width: 10),

          if (screenWidth >= 1050)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 140),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.fullName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),

                  Text(
                    user.role.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),

          const SizedBox(width: 6),

          // LOGOUT
          IconButton(
            tooltip: 'Logout',
            onPressed: onLogout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
    );
  }
}

// =====================================================
// MODULE PLACEHOLDER
// =====================================================

class ModulePlaceholder extends StatelessWidget {
  final String moduleName;

  const ModulePlaceholder({super.key, required this.moduleName});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.construction, size: 70, color: AppColors.caramel),

            const SizedBox(height: 20),

            Text(
              '$moduleName Module',
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 10),

            const Text(
              'We will build this screen in the next development phase.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

// =====================================================
// MOBILE LAYOUT
// =====================================================

class MobileLayout extends StatelessWidget {
  final int selectedIndex;
  final Function(int) onMenuSelected;
  final List<String> menuItems;
  final List<IconData> menuIcons;
  final int lowStockCount;

  final void Function(bool darkMode, int colorIndex)? onAppearanceChanged;

  final List<int> visibleIndices;
  final AppUser user;
  final String selectedBusinessAccountKey;
  final ValueChanged<String> onBusinessAccountChanged;
  final VoidCallback onLogout;

  // LOW STOCK CALLBACK
  final ValueChanged<int> onLowStockChanged;

  const MobileLayout({
    super.key,
    required this.selectedIndex,
    required this.onMenuSelected,
    required this.menuItems,
    required this.menuIcons,
    required this.lowStockCount,
    required this.visibleIndices,
    required this.user,
    required this.selectedBusinessAccountKey,
    required this.onBusinessAccountChanged,
    required this.onLogout,
    required this.onLowStockChanged,
    this.onAppearanceChanged,
  });

  String get _selectedBusinessAccountLabel {
    if (selectedBusinessAccountKey == '__all__') return 'All Business Accounts';
    for (final account in user.businessAccounts) {
      if (account.id.toString() == selectedBusinessAccountKey) return account.displayName.trim().toUpperCase();
    }
    return 'Business Account';
  }

  Widget _getSelectedScreen() {
    switch (selectedIndex) {
      case 0:
        return DashboardContent(onNavigate: onMenuSelected);

      case 1:
        return const ProductsScreen();

      case 2:
        return InventoryScreen(onLowStockChanged: onLowStockChanged);

      case 3:
        return CustomersScreen(currentUser: user);

      case 4:
        return SalesOrdersScreen(currentUser: user);

      case 5:
        return QuotationsScreen(currentUser: user);

      case 6:
        return InvoicesScreen(currentUser: user);

      case 7:
        return const PaymentsScreen();

      case 8:
        return const PurchasesScreen();

      case 9:
        return const ReturnsScreen();

      case 10:
        return ReportsScreen(role: reportRoleFor(user));

      case 11:
        return SettingsScreen(onAppearanceChanged: onAppearanceChanged);

      case 12:
        return UserManagementScreen(currentUser: user);

      case 13:
        return const InvoiceSettingsScreen();

      default:
        return ModulePlaceholder(moduleName: menuItems[selectedIndex]);
    }
  }

  int _getBottomNavigationIndex() {
    switch (selectedIndex) {
      case 0:
        return 0;

      case 1:
        return 1;

      case 2:
        return 2;

      case 4:
        return 3;

      default:
        return 4;
    }
  }

  void _handleBottomNavigation(BuildContext context, int index) {
    if (index == 4) {
      _showMoreMenu(context);
      return;
    }

    // Home 0, Products 1, Stock 2, Sales 4.
    const tabToMenu = [0, 1, 2, 4];

    final menuIndex = tabToMenu[index];

    if (!visibleIndices.contains(menuIndex)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${menuItems[menuIndex]} is not available for your role',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    onMenuSelected(menuIndex);
  }

  // MORE MENU
  void _showMoreMenu(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.background,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 18, 20, 10),
              child: Text(
                'More Modules',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),

            for (final moduleIndex in visibleIndices.where((i) => i >= 3 && i != 4))
              Material(
                color: Colors.transparent,
                child: ListTile(
                  leading: Icon(
                    _mobileMenuIcon(moduleIndex),
                    color: AppColors.woodBrown,
                  ),
                  title: Text(menuItems[moduleIndex]),
                  selected: selectedIndex == moduleIndex,
                  onTap: () {
                    Navigator.pop(sheetContext);
                    onMenuSelected(moduleIndex);
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  IconData _mobileMenuIcon(int index) {
    const icons = [
      Icons.dashboard_outlined,
      Icons.chair_outlined,
      Icons.inventory_2_outlined,
      Icons.people_outline,
      Icons.shopping_cart_outlined,
      Icons.request_quote_outlined,
      Icons.receipt_long_outlined,
      Icons.payments_outlined,
      Icons.local_shipping_outlined,
      Icons.assignment_return_outlined,
      Icons.bar_chart_outlined,
      Icons.settings_outlined,
      Icons.manage_accounts_outlined,
      Icons.picture_as_pdf_outlined,
    ];

    return index >= 0 && index < icons.length ? icons[index] : Icons.apps;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      drawer: Drawer(
        width: 280,
        elevation: 16,
        child: AppSidebar(
          width: 280,
          selectedIndex: selectedIndex,
          menuItems: menuItems,
          menuIcons: menuIcons,
          visibleIndices: visibleIndices,
          lowStockCount: lowStockCount,
          onMenuSelected: (index) {
            onMenuSelected(index);
            Navigator.of(context).pop();
          },
        ),
      ),

      appBar: AppBar(
        automaticallyImplyLeading: false,
        toolbarHeight: 60,
        titleSpacing: 4,
        leadingWidth: 48,
        leading: selectedIndex == 0
            ? Builder(
                builder: (scaffoldContext) => IconButton(
                  tooltip: 'Open navigation menu',
                  icon: const Icon(Icons.menu),
                  onPressed: () => Scaffold.of(scaffoldContext).openDrawer(),
                ),
              )
            : IconButton(
                tooltip: 'Back to Dashboard',
                icon: const Icon(Icons.arrow_back),
                onPressed: () => onMenuSelected(0),
              ),
        title: const Text(
          'Valarmathi Industries',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        backgroundColor: const Color(0xFF082F52),
        foregroundColor: Colors.white,
        actions: [
          // Business-account selection and logout share one compact menu on mobile.
          PopupMenuButton<String>(
            tooltip: 'Business account and logout options',
            icon: const Icon(Icons.more_vert),
            onSelected: (value) {
              if (value == '__logout__') {
                onLogout();
              } else {
                onBusinessAccountChanged(value);
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem<String>(
                enabled: false,
                child: Text(
                  'SELECT BUSINESS ACCOUNT',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey,
                  ),
                ),
              ),
              CheckedPopupMenuItem<String>(
                value: '__all__',
                checked: selectedBusinessAccountKey == '__all__',
                child: const Text('All Business Accounts'),
              ),
              for (final account in user.businessAccounts)
                CheckedPopupMenuItem<String>(
                  value: account.id.toString(),
                  checked: account.id.toString() == selectedBusinessAccountKey,
                  child: Text(account.displayName.trim().toUpperCase()),
                ),
              const PopupMenuDivider(),
              const PopupMenuItem<String>(
                value: '__logout__',
                child: Row(
                  children: [
                    Icon(Icons.logout, size: 19),
                    SizedBox(width: 10),
                    Text('Logout'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),

      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
            child: Text(
              '${user.role.label}  |  $_selectedBusinessAccountLabel',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),

          Expanded(child: _getSelectedScreen()),
        ],
      ),

      bottomNavigationBar: NavigationBar(
        indicatorColor: const Color(0xFFDDF3C8),
        selectedIndex: _getBottomNavigationIndex(),
        onDestinationSelected: (index) =>
            _handleBottomNavigation(context, index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            label: 'Home',
          ),

          NavigationDestination(
            icon: Icon(Icons.chair_outlined),
            label: 'Products',
          ),

          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            label: 'Stock',
          ),

          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            label: 'Sales',
          ),

          NavigationDestination(icon: Icon(Icons.menu), label: 'More'),
        ],
      ),
    );
  }
}
