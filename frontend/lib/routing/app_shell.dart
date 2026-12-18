import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/config/app_config.dart';
import '../core/network/api_client.dart';
import '../core/theme/app_colors.dart';
import '../models/auth/app_user.dart';
import '../models/auth/auth_session.dart';
import '../models/auth/business_account.dart';
import '../widgets/app_header.dart';
import '../widgets/app_sidebar.dart';
import 'app_modules.dart';

/// Opens a module by its index in [kAppModules], but only when the logged-in
/// user's (mock) permissions allow it.
void openModule(BuildContext context, AuthSession session, int index) {
  final user = session.user;
  if (user == null || index < 0 || index >= kAppModules.length) return;

  final module = kAppModules[index];
  if (!user.canAccess(module.name)) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${module.name} is not available for your role'),
        duration: const Duration(seconds: 2),
      ),
    );
    return;
  }
  context.go(module.path);
}

/// Common frame (sidebar + header on desktop, app bar + bottom bar on
/// mobile) around every module page.
class AppShell extends StatelessWidget {
  final AuthSession session;

  /// Index in [kAppModules] of the page being shown.
  final int moduleIndex;
  final Widget child;

  const AppShell({
    super.key,
    required this.session,
    required this.moduleIndex,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final user = session.user;
        if (user == null) return const SizedBox.shrink();

        final visibleIndices = [
          for (int i = 0; i < kAppModules.length; i++)
            if (user.canAccess(kAppModules[i].name)) i,
        ];

        void select(int index) => openModule(context, session, index);

        void changeAccount(BusinessAccount account) {
          session.setAccount(account);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${account.isOverall ? 'Showing' : 'Now working in'} ${account.name}'),
              duration: const Duration(seconds: 2),
            ),
          );
        }

        // New key = the page is rebuilt, so no data of the old account stays on screen.
        final page = KeyedSubtree(
          key: ValueKey<int?>(session.selectedAccount?.id),
          child: child,
        );

        if (MediaQuery.of(context).size.width < 800) {
          return _MobileShell(
            moduleIndex: moduleIndex,
            visibleIndices: visibleIndices,
            user: user,
            accountOptions: session.accountOptions,
            selectedAccount: session.selectedAccount,
            selectedBranch: session.selectedBranch,
            onSelect: select,
            onAccountChanged: changeAccount,
            onBranchChanged: (branch) {
              session.setBranch(branch);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Branch switched to $branch'),
                  duration: const Duration(seconds: 2),
                ),
              );
            },
            onLogout: session.logout,
            child: page,
          );
        }

        return Scaffold(
          body: Row(
            children: [
              AppSidebar(
                selectedIndex: moduleIndex,
                menuItems: [for (final m in kAppModules) m.name],
                menuIcons: [for (final m in kAppModules) m.icon],
                visibleIndices: visibleIndices,
                onMenuSelected: select,
              ),
              Expanded(
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: AppHeader(
                            user: user,
                            accountOptions: session.accountOptions,
                            selectedAccount: session.selectedAccount,
                            onAccountChanged: changeAccount,
                            onLogout: session.logout,
                          ),
                        ),
                        _BranchSelector(
                          branches: user.branches,
                          selectedBranch: session.selectedBranch,
                          onChanged: (branch) {
                            session.setBranch(branch);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Branch switched to $branch'),
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                    Expanded(child: page),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// =====================================================
// MOBILE FRAME
// =====================================================

class _MobileShell extends StatelessWidget {
  final int moduleIndex;
  final List<int> visibleIndices;
  final AppUser user;
  final List<BusinessAccount> accountOptions;
  final BusinessAccount? selectedAccount;
  final String selectedBranch;
  final ValueChanged<int> onSelect;
  final ValueChanged<BusinessAccount> onAccountChanged;
  final ValueChanged<String> onBranchChanged;
  final VoidCallback onLogout;
  final Widget child;

  const _MobileShell({
    required this.moduleIndex,
    required this.visibleIndices,
    required this.user,
    required this.accountOptions,
    required this.selectedAccount,
    required this.selectedBranch,
    required this.onSelect,
    required this.onAccountChanged,
    required this.onBranchChanged,
    required this.onLogout,
    required this.child,
  });

  int _bottomNavigationIndex() {
    switch (moduleIndex) {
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

    // Bottom tab -> module index: Home 0, Products 1, Stock 2, Sales 4.
    const tabToModule = [0, 1, 2, 4];
    onSelect(tabToModule[index]);
  }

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
            for (final index in visibleIndices.where((i) => i >= 3))
              Material(
                color: Colors.transparent,
                child: ListTile(
                  leading: Icon(
                    kAppModules[index].icon,
                    color: AppColors.primaryBlue,
                  ),
                  title: Text(kAppModules[index].name),
                  selected: moduleIndex == index,
                  onTap: () {
                    Navigator.pop(sheetContext);
                    onSelect(index);
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Valarmathi Industries',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        backgroundColor: const Color(0xFF082F52),
        foregroundColor: Colors.white,
        actions: [
          if (accountOptions.length > 1)
            PopupMenuButton<BusinessAccount>(
              tooltip: 'Select account',
              icon: const Icon(Icons.business_outlined),
              onSelected: onAccountChanged,
              itemBuilder: (context) => [
                for (final account in accountOptions)
                  CheckedPopupMenuItem<BusinessAccount>(
                    value: account,
                    checked: account == selectedAccount,
                    child: Text(account.name),
                  ),
              ],
            ),
          if (user.branches.length > 1)
            PopupMenuButton<String>(
              tooltip: 'Select branch',
              icon: const Icon(Icons.store_outlined),
              onSelected: onBranchChanged,
              itemBuilder: (context) => [
                for (final branch in user.branches)
                  CheckedPopupMenuItem<String>(
                    value: branch,
                    checked: branch == selectedBranch,
                    child: Text(branch),
                  ),
              ],
            ),
          IconButton(
            tooltip: 'Logout',
            icon: const Icon(Icons.logout),
            onPressed: onLogout,
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
            child: Text(
              '${user.role.label}  |  ${selectedAccount?.name ?? 'No account'}  |  $selectedBranch',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(child: child),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        indicatorColor: const Color(0xFFDDF3C8),
        selectedIndex: _bottomNavigationIndex(),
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


/// Desktop branch selector shown beside the account selector.
class _BranchSelector extends StatelessWidget {
  final List<String> branches;
  final String selectedBranch;
  final ValueChanged<String> onChanged;

  const _BranchSelector({
    required this.branches,
    required this.selectedBranch,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    if (branches.isEmpty) return const SizedBox.shrink();
    final safeValue = branches.contains(selectedBranch)
        ? selectedBranch
        : branches.first;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 210),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: safeValue,
            isExpanded: true,
            icon: const Icon(Icons.keyboard_arrow_down_rounded),
            hint: const Text('Select branch'),
            items: branches.map((branch) => DropdownMenuItem<String>(
              value: branch,
              child: Text(branch, maxLines: 1, overflow: TextOverflow.ellipsis),
            )).toList(),
            onChanged: (value) {
              if (value != null && value != selectedBranch) onChanged(value);
            },
          ),
        ),
      ),
    );
  }
}

// =====================================================
// BACKEND MODULE CHECK
// =====================================================

/// When a module page opens, calls its main backend API
/// (GET /api/<module>). The backend decides if this user may enter:
///   401 -> session ended, back to login
///   403 -> module not allowed for this user, back to dashboard
/// Any other error (server not running) only shows a message.
class ModuleAccessGate extends StatefulWidget {
  final AuthSession session;
  final AppModule module;
  final Widget child;

  const ModuleAccessGate({
    super.key,
    required this.session,
    required this.module,
    required this.child,
  });

  @override
  State<ModuleAccessGate> createState() => _ModuleAccessGateState();
}

class _ModuleAccessGateState extends State<ModuleAccessGate> {
  @override
  void initState() {
    super.initState();
    if (AppConfig.useBackend) _check();
  }

  Future<void> _check() async {
    try {
      await ApiClient.instance.get(widget.module.apiPath);
    } on ApiException catch (e) {
      if (!mounted) return;

      if (e.isUnauthorized) {
        widget.session.logout();
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), duration: const Duration(seconds: 3)),
      );

      // Never loop: the dashboard itself is the fallback page.
      if (e.isForbidden && widget.module.path != AppRoutes.dashboard) {
        context.go(AppRoutes.dashboard);
      }
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
