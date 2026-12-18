import 'package:flutter/material.dart';

import '../../core/network/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/validators.dart';
import '../../models/auth/app_user.dart';
import '../../models/auth/user_store.dart';

/// Add / Edit user page. Pops with a success message when saved.
/// Saved through [UserStore] (backend /api/users). Only the Owner opens this page.
class UserFormScreen extends StatefulWidget {
  final AppUser currentUser;
  final AppUser? existing;

  const UserFormScreen({
    super.key,
    required this.currentUser,
    this.existing,
  });

  @override
  State<UserFormScreen> createState() => _UserFormScreenState();
}

class _UserFormScreenState extends State<UserFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _store = UserStore.instance;

  late final TextEditingController _nameController;
  late final TextEditingController _usernameController;
  late final TextEditingController _emailController;
  late final TextEditingController _mobileController;
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  late UserRole _role;
  late Set<int> _accountIds;
  late Set<String> _modules;
  late bool _active;

  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  String? _accountError;
  bool _saving = false;


  static const Map<String, IconData> _moduleIcons = {
    'Dashboard': Icons.dashboard_outlined,
    'Products': Icons.inventory_2_outlined,
    'Inventory': Icons.warehouse_outlined,
    'Customers': Icons.people_outline,
    'Sales Orders': Icons.shopping_cart_outlined,
    'Quotations': Icons.request_quote_outlined,
    'Invoices': Icons.receipt_long_outlined,
    'Payments': Icons.payments_outlined,
    'Purchases': Icons.local_shipping_outlined,
    'Returns': Icons.assignment_return_outlined,
    'Reports': Icons.bar_chart_outlined,
    'Settings': Icons.settings_outlined,
    kUserManagementModule: Icons.manage_accounts_outlined,
  };

  bool get _isEdit => widget.existing != null;
  bool get _currentIsOwner => widget.currentUser.isOwner;

  /// Modules that can be handed out. User Management stays with the Owner only.
  List<String> get _assignableModules =>
      kModules.where((m) => m != kUserManagementModule).toList();

  @override
  void initState() {
    super.initState();
    final user = widget.existing;
    _nameController = TextEditingController(text: user?.fullName ?? '');
    _usernameController = TextEditingController(text: user?.username ?? '');
    _emailController = TextEditingController(text: user?.email ?? '');
    _mobileController = TextEditingController(text: user?.mobile ?? '');
    _role = user?.role ?? UserRole.subAdmin;
    // New user: no account is pre-selected - the Owner chooses on purpose.
    _accountIds = {...(user?.accounts.map((a) => a.id) ?? const <int>[])};
    _modules = {...(user?.allowedModules ?? ModulePresets.forRole(_role))};
    _modules.add('Dashboard');
    _active = user?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _mobileController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  InputDecoration _decoration(
    String label, {
    required IconData icon,
    Widget? suffix,
    String? hint,
  }) {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: color, width: width),
        );

    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon, size: 20),
      suffixIcon: suffix,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      enabledBorder: border(AppColors.border),
      focusedBorder: border(AppColors.primaryBlue, 1.6),
      errorBorder: border(AppColors.error),
      focusedErrorBorder: border(AppColors.error, 1.6),
    );
  }

  void _applyPreset(Set<String> preset) {
    setState(() {
      _modules = preset.where(_assignableModules.contains).toSet()
        ..add('Dashboard');
      // Keep User Management if a non-owner is editing someone who has it.
      if (!_currentIsOwner &&
          (widget.existing?.allowedModules.contains(kUserManagementModule) ??
              false)) {
        _modules.add(kUserManagementModule);
      }
    });
  }

  Future<void> _save() async {
    final valid = _formKey.currentState?.validate() ?? false;
    final hasAccount = _accountIds.isNotEmpty;
    setState(
        () => _accountError = hasAccount ? null : 'Select at least one account');
    if (!valid || !hasAccount) return;

    final existing = widget.existing;
    // Edit: a blank password keeps the old one. A typed password = the Owner
    // sets a new password (user forgot it); the user is logged out everywhere.
    final password = _passwordController.text.isEmpty && existing != null
        ? existing.password
        : _passwordController.text;

    final user = AppUser(
      id: existing?.id ?? _store.nextId(),
      fullName: _nameController.text.trim(),
      username: _usernameController.text.trim(),
      email: _emailController.text.trim(),
      mobile: normalizeMobile(_mobileController.text),
      password: password,
      role: _role,
      allowedModules: {..._modules, 'Dashboard'},
      accounts: _store.accounts.where((a) => _accountIds.contains(a.id)).toList(),
      isActive: _active,
    );

    setState(() => _saving = true);
    try {
      if (existing == null) {
        await _store.add(user);
      } else {
        await _store.update(user);
      }
      if (!mounted) return;
      Navigator.of(context).pop(
        existing == null
            ? '${user.fullName} added successfully'
            : '${user.fullName} updated successfully',
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isNarrow = MediaQuery.of(context).size.width < 700;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.navyBlue,
        foregroundColor: Colors.white,
        title: Text(_isEdit ? 'Edit User' : 'Add User'),
      ),
      body: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: ListView(
              padding: EdgeInsets.all(isNarrow ? 14 : 24),
              children: [
                _buildBasicDetails(),
                const SizedBox(height: 16),
                _buildCredentials(),
                const SizedBox(height: 16),
                _buildRoleAndAccounts(),
                const SizedBox(height: 16),
                _buildPermissions(),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: SafeArea(
          top: false,
          child: Align(
            heightFactor: 1,
            alignment: Alignment.centerRight,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textPrimary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 26,
                        vertical: 15,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.check, size: 18),
                    label: Text(_isEdit ? 'Save Changes' : 'Add User'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryBlue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 26,
                        vertical: 15,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------- Sections ----------------

  Widget _buildBasicDetails() {
    return _SectionCard(
      icon: Icons.person_outline,
      title: 'Basic Details',
      subtitle: 'Who is this user?',
      child: _FieldRow(
        columns: 2,
        children: [
          TextFormField(
            controller: _nameController,
            textInputAction: TextInputAction.next,
            textCapitalization: TextCapitalization.words,
            inputFormatters: Validators.nameInput,
            decoration: _decoration('Full Name', icon: Icons.badge_outlined),
            validator: Validators.fullName,
          ),
          TextFormField(
            controller: _usernameController,
            textInputAction: TextInputAction.next,
            decoration:
                _decoration('Username', icon: Icons.alternate_email_rounded),
            inputFormatters: Validators.noSpaces30,
            validator: (v) {
              final value = v?.trim() ?? '';
              final rule = Validators.username(value);
              if (rule != null) return rule;
              if (_store.usernameTaken(value, exceptId: widget.existing?.id)) {
                return 'This username is already used';
              }
              return null;
            },
          ),
          TextFormField(
            controller: _mobileController,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            decoration: _decoration(
              'Mobile Number',
              icon: Icons.phone_android_outlined,
              hint: '10-digit mobile number',
            ),
            inputFormatters: Validators.mobileInput,
            validator: (v) {
              final value = v?.trim() ?? '';
              final rule = Validators.mobile(value);
              if (rule != null) return rule;
              if (_store.mobileTaken(value, exceptId: widget.existing?.id)) {
                return 'This mobile number is already used';
              }
              return null;
            },
          ),
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            inputFormatters: Validators.emailInput,
            decoration: _decoration('Email', icon: Icons.mail_outline),
            validator: (v) {
              final value = v?.trim() ?? '';
              final rule = Validators.email(value);
              if (rule != null) return rule;
              if (_store.emailTaken(value, exceptId: widget.existing?.id)) {
                return 'This email is already used';
              }
              return null;
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCredentials() {
    return _SectionCard(
      icon: Icons.lock_outline,
      title: 'Login Credentials',
      subtitle: _isEdit
          ? 'Forgot password? Type a new one here. Leave blank to keep the current password'
          : 'Minimum 8 characters',
      child: _FieldRow(
        columns: 2,
        children: [
          TextFormField(
            controller: _passwordController,
            obscureText: _obscurePassword,
            textInputAction: TextInputAction.next,
            decoration: _decoration(
              _isEdit ? 'New Password' : 'Password',
              icon: Icons.lock_outline,
              suffix: IconButton(
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 20,
                ),
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
            inputFormatters: Validators.passwordInput,
            validator: (v) => Validators.newPassword(v, required: !_isEdit),
          ),
          TextFormField(
            controller: _confirmController,
            obscureText: _obscureConfirm,
            textInputAction: TextInputAction.done,
            decoration: _decoration(
              'Confirm Password',
              icon: Icons.lock_reset_outlined,
              suffix: IconButton(
                icon: Icon(
                  _obscureConfirm
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 20,
                ),
                onPressed: () =>
                    setState(() => _obscureConfirm = !_obscureConfirm),
              ),
            ),
            inputFormatters: Validators.passwordInput,
            validator: (v) =>
                Validators.confirmPassword(v, _passwordController.text),
          ),
        ],
      ),
    );
  }

  Widget _buildRoleAndAccounts() {
    return _SectionCard(
      icon: Icons.admin_panel_settings_outlined,
      title: 'Role & Account Access',
      subtitle: 'Choose the role, status and the business accounts this user can work in',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _FieldRow(
            columns: 2,
            children: [
              DropdownButtonFormField<UserRole>(
                value: _role,
                decoration:
                    _decoration('Role', icon: Icons.work_outline_rounded),
                items: const [
                  DropdownMenuItem(
                    value: UserRole.subAdmin,
                    child: Text('Sub Admin'),
                  ),
                  DropdownMenuItem(
                    value: UserRole.billingStaff,
                    child: Text('Billing Staff'),
                  ),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _role = value);
                  _applyPreset(ModulePresets.forRole(value));
                },
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(bottom: 6, left: 2),
                    child: Text(
                      'Account Status',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: true, label: Text('Active')),
                        ButtonSegment(value: false, label: Text('Inactive')),
                      ],
                      selected: {_active},
                      onSelectionChanged: (s) =>
                          setState(() => _active = s.first),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Text(
            'Account Access',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          _TileGrid(
            tiles: [
              for (final account in _store.accounts)
                _CheckTile(
                  label: account.name,
                  icon: Icons.business_outlined,
                  selected: _accountIds.contains(account.id),
                  onChanged: (selected) => setState(() {
                    selected
                        ? _accountIds.add(account.id)
                        : _accountIds.remove(account.id);
                    _accountError = null;
                  }),
                ),
            ],
          ),
          if (_accountError != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _accountError!,
                style: const TextStyle(color: AppColors.error, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPermissions() {
    final modules = _assignableModules;

    return _SectionCard(
      icon: Icons.verified_user_outlined,
      title: 'Module Permissions',
      subtitle:
          '${_modules.where(modules.contains).length} of ${modules.length} modules selected',
      trailing: Wrap(
        spacing: 4,
        children: [
          TextButton(
            onPressed: () => _applyPreset(ModulePresets.fullAccess),
            child: const Text('Full Access'),
          ),
          TextButton(
            onPressed: () => _applyPreset({'Dashboard'}),
            child: const Text('Clear'),
          ),
        ],
      ),
      child: _TileGrid(
        tiles: [
          for (final module in modules)
            _CheckTile(
              label: module,
              icon: _moduleIcons[module] ?? Icons.apps_outlined,
              selected: _modules.contains(module),
              // Dashboard is always available.
              onChanged: module == 'Dashboard'
                  ? null
                  : (selected) => setState(() {
                        selected ? _modules.add(module) : _modules.remove(module);
                      }),
            ),
        ],
      ),
    );
  }
}

// ---------------- Reusable layout pieces ----------------

class _SectionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget child;
  final Widget? trailing;

  const _SectionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.child,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: AppColors.primaryBlue.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 20, color: AppColors.primaryBlue),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 18),
          child,
        ],
      ),
    );
  }
}

/// Lays fields out in columns on wide screens and stacks them on narrow ones.
class _FieldRow extends StatelessWidget {
  final List<Widget> children;
  final int columns;

  const _FieldRow({required this.children, this.columns = 3});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 640
            ? columns
            : (constraints.maxWidth >= 420 && columns > 1 ? 2 : 1);
        const gap = 16.0;
        final width = (constraints.maxWidth - gap * (cols - 1)) / cols;

        return Wrap(
          spacing: gap,
          runSpacing: 16,
          crossAxisAlignment: WrapCrossAlignment.start,
          children: [
            for (final child in children) SizedBox(width: width, child: child),
          ],
        );
      },
    );
  }
}

/// Responsive grid of selectable tiles (accounts / modules).
class _TileGrid extends StatelessWidget {
  final List<Widget> tiles;

  const _TileGrid({required this.tiles});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final cols = w >= 700 ? 3 : (w >= 420 ? 2 : 1);
        const gap = 12.0;
        final width = (w - gap * (cols - 1)) / cols;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final tile in tiles) SizedBox(width: width, child: tile),
          ],
        );
      },
    );
  }
}

class _CheckTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final ValueChanged<bool>? onChanged; // null = locked (always on)

  const _CheckTile({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final locked = onChanged == null;

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: locked ? null : () => onChanged!(!selected),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primaryBlue.withOpacity(0.08)
              : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? AppColors.primaryBlue : AppColors.border,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: Checkbox(
                value: selected,
                activeColor: AppColors.primaryBlue,
                onChanged: locked ? null : (v) => onChanged!(v ?? false),
              ),
            ),
            const SizedBox(width: 8),
            Icon(icon, size: 18, color: AppColors.textSecondary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                locked ? '$label (always on)' : label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
