import 'app_user.dart';

/// Starting mock users (frontend demo only). Live data is kept in
/// [UserStore]; the Owner can add / edit users from User Management.
class MockAuth {
  MockAuth._();

  static final List<AppUser> seedUsers = [
    AppUser(
      id: 'u1',
      fullName: 'Valarmathi Owner',
      username: 'owner',
      email: 'owner@valarmathi.com',
      mobile: '9000000001',
      password: 'owner123',
      role: UserRole.owner,
      allowedModules: kModules.toSet(),
    ),
    AppUser(
      id: 'u2',
      fullName: 'Sub Admin',
      username: 'subadmin',
      email: 'subadmin@valarmathi.com',
      mobile: '9000000002',
      password: 'sub123',
      role: UserRole.subAdmin,
      allowedModules: {...ModulePresets.subAdmin},
    ),
    AppUser(
      id: 'u3',
      fullName: 'Billing Staff',
      username: 'billing',
      email: 'billing@valarmathi.com',
      mobile: '9000000003',
      password: 'bill123',
      role: UserRole.billingStaff,
      allowedModules: {...ModulePresets.billing},
    ),
  ];
}
