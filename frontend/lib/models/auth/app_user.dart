import 'business_account.dart';

export 'business_account.dart';

/// User roles supported by the billing application.
enum UserRole { owner, subAdmin, billingStaff }

extension UserRoleLabel on UserRole {
  String get label {
    switch (this) {
      case UserRole.owner:
        return 'Owner / Main Admin';
      case UserRole.subAdmin:
        return 'Sub Admin';
      case UserRole.billingStaff:
        return 'Billing Staff';
    }
  }
}

/// Legacy branch names retained for older demo screens that still use
/// branch-only mock data. The live API uses business accounts.
const List<String> kBranches = [
  'Dinesh Shop',
  'Dinesh Shop 2',
  'Dinesh Shop 3',
];

/// Every module a permission can be assigned for (same names as the menu).
const String kUserManagementModule = 'User Management';

const List<String> kModules = [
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
  kUserManagementModule,
];

/// Ready-made permission sets used by the Add User form.
class ModulePresets {
  ModulePresets._();

  /// Everything except User Management (only the Owner should grant it).
  static Set<String> get fullAccess =>
      kModules.where((module) => module != kUserManagementModule).toSet();

  static const Set<String> subAdmin = {
    'Dashboard',
    'Products',
    'Inventory',
    'Customers',
    'Sales Orders',
    'Quotations',
    'Invoices',
    'Payments',
    'Returns',
    'Reports',
  };

  static const Set<String> billing = {
    'Dashboard',
    'Customers',
    'Sales Orders',
    'Quotations',
    'Invoices',
    'Payments',
  };

  static Set<String> forRole(UserRole role) {
    switch (role) {
      case UserRole.owner:
        return kModules.toSet();
      case UserRole.subAdmin:
        return {...subAdmin};
      case UserRole.billingStaff:
        return {...billing};
    }
  }
}

/// Normalizes an Indian mobile number to its 10-digit form.
///
/// Removes spaces, punctuation, a leading +91/91 country code, and a
/// leading zero where present.
String normalizeMobile(String input) {
  var digits = input.replaceAll(RegExp(r'[^0-9]'), '');

  if (digits.length == 12 && digits.startsWith('91')) {
    digits = digits.substring(2);
  } else if (digits.length == 11 && digits.startsWith('0')) {
    digits = digits.substring(1);
  }

  return digits;
}

/// True when the input contains only digits and common phone symbols.
bool looksLikeMobile(String input) =>
    RegExp(r'^[+\d\s\-]+$').hasMatch(input.trim());

/// Valid 10-digit Indian mobile number (starts with 6, 7, 8, or 9).
bool isValidMobile(String input) =>
    RegExp(r'^[6-9]\d{9}$').hasMatch(normalizeMobile(input));

/// User model. Can be created from backend JSON or MockAuth for offline mode.
///
/// Both `businessAccounts` and the older `accounts` name are supported.
/// Both refer to the same underlying list, so older and newer screens can
/// continue using this model without losing assigned business accounts.
///
/// `branches` is retained for legacy mock screens.
class AppUser {
  final String id;
  final String fullName;
  final String username;
  final String email;
  final String mobile;

  /// Mock/offline only. Real backend authentication must not store plaintext
  /// passwords in the application model.
  final String password;

  final UserRole role;

  /// Module names (same as dashboard menu titles) this user may open.
  final Set<String> allowedModules;

  /// Business accounts this user may access.
  final List<BusinessAccount> businessAccounts;

  /// Legacy compatibility for existing branch-based screens.
  final List<String> branches;

  final bool isActive;

  const AppUser({
    required this.id,
    required this.fullName,
    required this.username,
    required this.email,
    required this.mobile,
    required this.password,
    required this.role,
    required this.allowedModules,
    List<BusinessAccount>? businessAccounts,
    List<BusinessAccount>? accounts,
    this.branches = const [],
    this.isActive = true,
  }) : businessAccounts =
           businessAccounts ?? accounts ?? kMockAccounts;

  /// Backward-compatible alias used by the second source file.
  List<BusinessAccount> get accounts => businessAccounts;

  bool get isOwner => role == UserRole.owner;

  /// The Owner can always open every module.
  bool canAccess(String module) =>
      isOwner || allowedModules.contains(module);

  String get initials {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';

    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }

    return (parts.first.substring(0, 1) +
            parts.last.substring(0, 1))
        .toUpperCase();
  }

  /// Builds a user from the backend JSON (login response or User Management).
  ///
  /// Accepts either `accounts` or `businessAccounts` from the API response,
  /// and either `modules` or `allowedModules` for permission data.
  factory AppUser.fromJson(Map<String, dynamic> json) {
    final rawAccounts =
        json['businessAccounts'] ?? json['accounts'] ?? const [];
    final rawModules =
        json['modules'] ?? json['allowedModules'] ?? const [];

    final parsedAccounts = <BusinessAccount>[];
    if (rawAccounts is List) {
      for (final item in rawAccounts) {
        if (item is Map<String, dynamic>) {
          parsedAccounts.add(BusinessAccount.fromJson(item));
        } else if (item is Map) {
          parsedAccounts.add(
            BusinessAccount.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    final parsedModules = <String>{};
    if (rawModules is List) {
      parsedModules.addAll(rawModules.map((module) => '$module'));
    }

    return AppUser(
      id: '${json['id'] ?? ''}',
      fullName: (json['fullName'] ?? '').toString(),
      username: (json['username'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      mobile: (json['mobile'] ?? '').toString(),
      password: '', // Never retain a backend password on the device.
      role: roleFromCode((json['role'] ?? '').toString()),
      allowedModules: parsedModules,
      businessAccounts: parsedAccounts,
      branches: (json['branches'] is List)
          ? (json['branches'] as List).map((branch) => '$branch').toList()
          : const [],
      isActive: json['isActive'] as bool? ?? true,
    );
  }

  /// Converts backend role codes into application roles.
  static UserRole roleFromCode(String code) {
    switch (code) {
      case 'owner':
        return UserRole.owner;
      case 'sub_admin':
      case 'subAdmin':
        return UserRole.subAdmin;
      case 'billing_staff':
      case 'billingStaff':
      case 'auditor':
      default:
        return UserRole.billingStaff;
    }
  }

  /// Converts application roles into backend role codes.
  static String roleToCode(UserRole role) {
    switch (role) {
      case UserRole.owner:
        return 'owner';
      case UserRole.subAdmin:
        return 'sub_admin';
      case UserRole.billingStaff:
        return 'billing_staff';
    }
  }

  /// Creates an updated copy while preserving fields not supplied.
  ///
  /// Both `businessAccounts` and `accounts` are accepted for compatibility.
  AppUser copyWith({
    String? fullName,
    String? username,
    String? email,
    String? mobile,
    String? password,
    UserRole? role,
    Set<String>? allowedModules,
    List<BusinessAccount>? businessAccounts,
    List<BusinessAccount>? accounts,
    List<String>? branches,
    bool? isActive,
  }) {
    return AppUser(
      id: id,
      fullName: fullName ?? this.fullName,
      username: username ?? this.username,
      email: email ?? this.email,
      mobile: mobile ?? this.mobile,
      password: password ?? this.password,
      role: role ?? this.role,
      allowedModules: allowedModules ?? this.allowedModules,
      businessAccounts:
          businessAccounts ?? accounts ?? this.businessAccounts,
      branches: branches ?? this.branches,
      isActive: isActive ?? this.isActive,
    );
  }
}
