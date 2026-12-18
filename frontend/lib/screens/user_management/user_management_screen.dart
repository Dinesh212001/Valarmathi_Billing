import 'package:flutter/material.dart';

import '../../core/config/app_config.dart';
import '../../core/network/api_client.dart';
import '../../models/auth/app_user.dart';
import '../../models/auth/user_store.dart';
import '../../core/theme/app_colors.dart';
import 'user_form_screen.dart';

/// User Management. Data comes from the backend through [UserStore]
/// (/api/users - Owner only). The Owner can add / edit users, set a new
/// password for someone who forgot it, activate / deactivate them and choose
/// their business accounts and module permissions.
class UserManagementScreen extends StatefulWidget {
  final AppUser currentUser;

  const UserManagementScreen({super.key, required this.currentUser});

  @override
  State<UserManagementScreen> createState() => _UserManagementScreenState();
}

class _UserManagementScreenState extends State<UserManagementScreen> {
  AppUser get currentUser => widget.currentUser;

  @override
  void initState() {
    super.initState();
    if (AppConfig.useBackend) UserStore.instance.load();
  }

  Future<void> _toggle(BuildContext context, AppUser user, bool active) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await UserStore.instance.setActive(user.id, active);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${user.fullName} is now ${active ? 'Active' : 'Inactive'}',
          ),
        ),
      );
    } on ApiException catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
      );
    }
  }

  Future<void> _openForm(BuildContext context, {AppUser? existing}) async {
    final message = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => UserFormScreen(
          currentUser: currentUser,
          existing: existing,
        ),
      ),
    );
    if (message != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppColors.success,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = UserStore.instance;
    final isNarrow = MediaQuery.of(context).size.width < 700;

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final users = store.users;

        if (AppConfig.useBackend && store.loading) {
          return const Center(child: CircularProgressIndicator());
        }
        if (store.error != null) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(store.error!, style: const TextStyle(color: AppColors.error)),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: store.load,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                ),
              ],
            ),
          );
        }

        return SingleChildScrollView(
          padding: EdgeInsets.all(isNarrow ? 16 : 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 16,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'User Management',
                        style: TextStyle(
                          fontSize: 27,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      SizedBox(height: 5),
                      Text(
                        'Add users and choose what each one can access',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                  ElevatedButton.icon(
                    onPressed: () => _openForm(context),
                    icon: const Icon(Icons.person_add_alt_1_outlined),
                    label: const Text('Add User'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryBlue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 15,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              for (final user in users)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _UserCard(
                    user: user,
                    isSelf: user.id == currentUser.id,
                    canManage: !user.isOwner && user.id != currentUser.id,
                    onEdit: () => _openForm(context, existing: user),
                    onToggle: (active) => _toggle(context, user, active),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _UserCard extends StatelessWidget {
  final AppUser user;
  final bool isSelf;
  final bool canManage;
  final VoidCallback onEdit;
  final ValueChanged<bool> onToggle;

  const _UserCard({
    required this.user,
    required this.isSelf,
    required this.canManage,
    required this.onEdit,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final moduleText = user.isOwner
        ? 'Full access to all modules'
        : '${user.allowedModules.length} of ${kModules.length} modules';
    final accountText = user.accounts.isEmpty
        ? 'No account'
        : user.accounts.map((a) => a.name).join(', ');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            backgroundColor: user.isActive
                ? AppColors.primaryBlue
                : AppColors.textSecondary,
            child: Text(
              user.initials,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      user.fullName + (isSelf ? ' (You)' : ''),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    _Badge(
                      text: user.role.label,
                      color: AppColors.primaryBlue,
                    ),
                    _Badge(
                      text: user.isActive ? 'Active' : 'Inactive',
                      color: user.isActive ? AppColors.success : AppColors.error,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${user.mobile}  |  ${user.email}',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Accounts: $accountText',
                  style: const TextStyle(fontSize: 12.5),
                ),
                const SizedBox(height: 2),
                Text(
                  'Access: $moduleText',
                  style: const TextStyle(fontSize: 12.5),
                ),
              ],
            ),
          ),
          if (canManage)
            Column(
              children: [
                IconButton(
                  tooltip: 'Edit user / permissions',
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined),
                ),
                Switch(
                  value: user.isActive,
                  activeColor: AppColors.success,
                  onChanged: onToggle,
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String text;
  final Color color;

  const _Badge({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
