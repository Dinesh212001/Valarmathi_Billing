import '../core/network/api_client.dart';
import '../models/auth/app_user.dart';
import '../models/auth/business_account.dart';

/// User Management calls (Owner only):
///   GET   /api/users/meta        accounts for the form
///   GET   /api/users
///   POST  /api/users
///   PUT   /api/users/:id         (a password in the body = Owner sets a new password)
///   PATCH /api/users/:id/status
/// All methods throw [ApiException] when the server refuses.
class UsersService {
  UsersService._();

  /// Business accounts the Owner can give to a user.
  static Future<List<BusinessAccount>> fetchAccounts() async {
    final meta =
        await ApiClient.instance.get('/users/meta') as Map<String, dynamic>;
    return [
      for (final a in meta['accounts'] as List)
        BusinessAccount.fromJson(a as Map<String, dynamic>),
    ];
  }

  static Future<List<AppUser>> fetchUsers() async {
    final list = await ApiClient.instance.get('/users') as List;
    return [
      for (final j in list) AppUser.fromJson(j as Map<String, dynamic>),
    ];
  }

  static Future<AppUser> create(AppUser user) async {
    final data = await ApiClient.instance.post('/users', _body(user))
        as Map<String, dynamic>;
    return AppUser.fromJson(data);
  }

  static Future<AppUser> update(AppUser user) async {
    final data = await ApiClient.instance.put('/users/${user.id}', _body(user))
        as Map<String, dynamic>;
    return AppUser.fromJson(data);
  }

  static Future<AppUser> setActive(String id, bool active) async {
    final data = await ApiClient.instance
        .patch('/users/$id/status', {'isActive': active}) as Map<String, dynamic>;
    return AppUser.fromJson(data);
  }

  static Map<String, dynamic> _body(AppUser u) => {
        'fullName': u.fullName,
        'username': u.username,
        'mobile': u.mobile,
        'email': u.email,
        // Sent only when the Owner typed one (new user, or "forgot password").
        if (u.password.isNotEmpty) 'password': u.password,
        'role': AppUser.roleToCode(u.role),
        'isActive': u.isActive,
        'accountIds': [for (final a in u.accounts) a.id],
        'modules': u.allowedModules.toList(),
      };
}
