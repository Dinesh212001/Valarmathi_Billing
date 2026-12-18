import 'package:flutter/foundation.dart';

import '../../core/config/app_config.dart';
import '../../core/network/api_client.dart';
import '../../services/users_service.dart';
import 'app_user.dart';
import 'business_account.dart';
import 'mock_auth.dart';

/// Result returned by the local/offline login helper.
class LoginResult {
  final AppUser? user;
  final String? error;

  const LoginResult.success(AppUser this.user) : error = null;
  const LoginResult.failure(String this.error) : user = null;
}

/// Central user store shared by Login and User Management.
///
/// Backend mode:
/// - load() retrieves business accounts and users from the API.
/// - add(), update() and setActive() call the user API.
///
/// Offline mode:
/// - The store uses an in-memory list.
/// - Changes are lost when the application restarts.
///
/// Demo users are excluded from release builds.
class UserStore extends ChangeNotifier {
  UserStore._();

  static final UserStore instance = UserStore._();

  // Demo users exist only in debug / offline mode. kReleaseMode is a
  // compile-time constant, so mock users and demo passwords are excluded
  // from production builds.
  final List<AppUser> _users =
      kReleaseMode ? <AppUser>[] : List<AppUser>.of(MockAuth.seedUsers);

  List<BusinessAccount> _accounts =
      List<BusinessAccount>.of(kMockAccounts);

  int _counter = 100;
  bool _loading = false;
  String? _error;

  List<AppUser> get users => List<AppUser>.unmodifiable(_users);

  /// Business accounts available for assignment in the user form.
  List<BusinessAccount> get accounts =>
      List<BusinessAccount>.unmodifiable(_accounts);

  bool get loading => _loading;
  String? get error => _error;

  String nextId() => 'u${++_counter}';

  /// Loads users and business accounts from the backend when enabled.
  ///
  /// Errors are retained in [error] for the UI to display. The loading state
  /// is reset even if an unexpected exception occurs.
  Future<void> load() async {
    if (!AppConfig.useBackend) return;

    _loading = true;
    _error = null;
    notifyListeners();

    try {
      _accounts = await UsersService.fetchAccounts();

      final fetchedUsers = await UsersService.fetchUsers();
      _users
        ..clear()
        ..addAll(fetchedUsers);
    } on ApiException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = e.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Offline/demo login using username or mobile number (not email).
  ///
  /// Backend authentication should use the authentication service; this method
  /// only checks the in-memory users list.
  LoginResult login(String usernameOrMobile, String password) {
    final input = usernameOrMobile.trim().toLowerCase();
    final inputMobile =
        looksLikeMobile(input) ? normalizeMobile(input) : null;

    for (final user in _users) {
      final matches = user.username.toLowerCase() == input ||
          (inputMobile != null && user.mobile == inputMobile);

      if (matches && user.password == password) {
        if (!user.isActive) {
          return const LoginResult.failure(
            'This account is inactive. Please contact the Owner.',
          );
        }
        return LoginResult.success(user);
      }
    }

    return const LoginResult.failure('Invalid username or password.');
  }

  bool usernameTaken(String username, {String? exceptId}) => _users.any(
        (user) =>
            user.id != exceptId &&
            user.username.toLowerCase() == username.trim().toLowerCase(),
      );

  bool emailTaken(String email, {String? exceptId}) => _users.any(
        (user) =>
            user.id != exceptId &&
            user.email.isNotEmpty &&
            user.email.toLowerCase() == email.trim().toLowerCase(),
      );

  bool mobileTaken(String mobile, {String? exceptId}) => _users.any(
        (user) =>
            user.id != exceptId &&
            user.mobile == normalizeMobile(mobile),
      );

  /// Adds a user locally or through the backend, depending on configuration.
  Future<void> add(AppUser user) async {
    if (!AppConfig.useBackend) {
      _users.add(user);
      notifyListeners();
      return;
    }

    final createdUser = await UsersService.create(user);
    _users.add(createdUser);
    notifyListeners();
  }

  /// Updates an existing user locally or through the backend.
  Future<void> update(AppUser user) async {
    final index = _users.indexWhere((existing) => existing.id == user.id);
    if (index == -1) return;

    if (!AppConfig.useBackend) {
      _users[index] = user;
      notifyListeners();
      return;
    }

    final updatedUser = await UsersService.update(user);
    _users[index] = updatedUser;
    notifyListeners();
  }

  /// Activates or deactivates a user locally or through the backend.
  Future<void> setActive(String id, bool active) async {
    final index = _users.indexWhere((user) => user.id == id);
    if (index == -1) return;

    if (!AppConfig.useBackend) {
      _users[index] = _users[index].copyWith(isActive: active);
      notifyListeners();
      return;
    }

    final updatedUser = await UsersService.setActive(id, active);
    _users[index] = updatedUser;
    notifyListeners();
  }
}
