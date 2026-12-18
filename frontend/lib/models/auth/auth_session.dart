import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/app_config.dart';
import '../../core/network/api_client.dart';
import '../../services/auth_service.dart';
import 'app_user.dart';
import 'business_account.dart';

/// Tracks the signed-in user and the currently selected business account.
///
/// Supports both:
/// - The newer backend/business-account session flow.
/// - Legacy branch selection used by older screens.
///
/// The application router can listen to this ChangeNotifier to react to
/// login, logout, session restoration, and account/branch changes.
class AuthSession extends ChangeNotifier {
  AuthSession() {
    // When the API client cannot refresh the session, return to login.
    ApiClient.instance.onSessionExpired = _onSessionExpired;
  }

  static const String _accountKeyPrefix = 'valarmathi_account_';

  AppUser? _user;
  BusinessAccount? _selectedAccount;
  String _selectedBranch = kBranches.first;
  bool _restoring = AppConfig.useBackend;

  AppUser? get user => _user;

  bool get isLoggedIn => _user != null;

  /// True while the app checks whether an existing backend session is valid.
  bool get isRestoring => _restoring;

  /// Currently selected business account (new account-based UI).
  BusinessAccount? get selectedAccount => _selectedAccount;

  /// True when the user selected the Overall (read-only) account view.
  bool get isOverall => _selectedAccount?.isOverall ?? false;

  /// Legacy selected branch name for older branch-based screens.
  String get selectedBranch => _selectedBranch;

  /// Header dropdown items: Overall first when the user has multiple accounts.
  List<BusinessAccount> get accountOptions {
    final accounts = _user?.businessAccounts ?? const <BusinessAccount>[];
    return accounts.length > 1
        ? [BusinessAccount.overall, ...accounts]
        : List<BusinessAccount>.of(accounts);
  }

  /// Calls this once during application startup.
  ///
  /// In backend mode, attempts to restore the login using the refresh
  /// mechanism. In offline mode, restoration is completed immediately.
  Future<void> restore() async {
    if (!AppConfig.useBackend) {
      _restoring = false;
      notifyListeners();
      return;
    }

    _restoring = true;
    notifyListeners();

    try {
      final restoredUser = await AuthService.restore();
      if (restoredUser != null) {
        await _start(restoredUser);
      }
    } catch (_) {
      // A failed restore leaves the user logged out. The UI can show login.
      _clearLocal(notify: false);
    } finally {
      _restoring = false;
      notifyListeners();
    }
  }

  /// Starts a session after successful authentication.
  Future<void> login(AppUser user) => _start(user);

  Future<void> _start(AppUser user) async {
    _user = user;

    // Keep legacy branch state valid for users/screens that still use it.
    _selectedBranch =
        user.branches.isNotEmpty ? user.branches.first : kBranches.first;

    _selectedAccount = await _initialAccount(user);

    _syncBranchToApi();
    _syncAccountToApi();
    notifyListeners();
  }

  /// Selects the only available account, or Overall for multiple accounts.
  /// Restores the user's previous selection after a browser/app restart.
  Future<BusinessAccount?> _initialAccount(AppUser user) async {
    final accounts = user.businessAccounts;
    if (accounts.isEmpty) return null;

    final fallback =
        accounts.length > 1 ? BusinessAccount.overall : accounts.first;

    if (accounts.length < 2) return fallback;

    try {
      final preferences = await SharedPreferences.getInstance();
      final savedId = preferences.getInt('$_accountKeyPrefix${user.id}');

      if (savedId == BusinessAccount.overall.id) {
        return BusinessAccount.overall;
      }

      for (final account in accounts) {
        if (account.id == savedId) return account;
      }
    } catch (_) {
      // Preferences may be unavailable; use the normal fallback.
    }

    return fallback;
  }

  /// Logs out locally and asks the backend to revoke the refresh session.
  void logout() {
    final savedRefreshToken = ApiClient.instance.refreshToken;

    if (AppConfig.useBackend) {
      unawaited(AuthService.logout(savedRefreshToken));
    }

    _clearLocal();
  }

  void _onSessionExpired() {
    if (_user == null) return;
    _clearLocal();
  }

  void _clearLocal({bool notify = true}) {
    _user = null;
    _selectedAccount = null;
    _selectedBranch = kBranches.first;

    // Clears access token, refresh token, selected account and branch headers.
    ApiClient.instance.clear();

    if (notify) notifyListeners();
  }

  /// Changes the selected business account from the header dropdown.
  ///
  /// The selection is synchronized with ApiClient and persisted per user.
  void setAccount(BusinessAccount account) {
    if (_selectedAccount?.id == account.id) return;

    _selectedAccount = account;
    _syncAccountToApi();
    notifyListeners();

    final currentUser = _user;
    if (currentUser != null) {
      SharedPreferences.getInstance()
          .then(
            (preferences) => preferences.setInt(
              '$_accountKeyPrefix${currentUser.id}',
              account.id,
            ),
          )
          .catchError((_) => false);
    }
  }

  /// Legacy branch selector retained for older screens.
  void setBranch(String branch) {
    if (_selectedBranch == branch) return;

    _selectedBranch = branch;
    _syncBranchToApi();
    notifyListeners();
  }

  /// Synchronizes the selected business account with every API request.
  ///
  /// Overall is represented by accountScope = 'all'. A specific account is
  /// represented by its numeric ID. The numeric businessAccountId is also
  /// populated for API code that uses the newer account header.
  void _syncAccountToApi() {
    final account = _selectedAccount;
    final api = ApiClient.instance;

    if (account == null) {
      api
        ..accountScope = null
        ..businessAccountId = null;
      return;
    }

    if (account.isOverall) {
      api
        ..accountScope = 'all'
        ..businessAccountId = null;
    } else {
      api
        ..accountScope = '${account.id}'
        ..businessAccountId = account.id;
    }
  }

  /// Backward-compatible alias for the earlier account synchronization helper.
  /// Also synchronizes the numeric business account ID.
  void _syncToApi() {
    _syncAccountToApi();
  }

  /// Synchronizes the legacy selected branch with the API client.
  void _syncBranchToApi() {
    final api = ApiClient.instance;
    api.branchId = api.branchIdByName[_selectedBranch];
  }
}
