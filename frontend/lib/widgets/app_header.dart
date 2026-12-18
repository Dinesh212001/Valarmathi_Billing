import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../models/auth/app_user.dart';
import '../models/auth/business_account.dart';

class AppHeader extends StatelessWidget {
  final AppUser user;
  final List<BusinessAccount> accountOptions; // Overall + the user's accounts
  final BusinessAccount? selectedAccount;
  final ValueChanged<BusinessAccount> onAccountChanged;
  final VoidCallback onLogout;

  const AppHeader({
    super.key,
    required this.user,
    required this.accountOptions,
    required this.selectedAccount,
    required this.onAccountChanged,
    required this.onLogout,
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
          const Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Welcome back!',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Color(0xFF123D68),
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'Manage your furniture business',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Color(0xFF657F9B), fontSize: 13),
                ),
              ],
            ),
          ),

          // BUSINESS ACCOUNT SELECTOR (Valarmathi / Sri Valarmathi ...)
          // Everything below (lists, invoice numbers, reports) belongs to this account.
          Container(
            height: 43,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFFAFCFF),
              border: Border.all(color: const Color(0xFFDCE7F2)),
              borderRadius: BorderRadius.circular(13),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<BusinessAccount>(
                value: accountOptions.contains(selectedAccount)
                    ? selectedAccount
                    : null,
                hint: const Text('No account'),
                icon: const Icon(Icons.keyboard_arrow_down, size: 18),
                borderRadius: BorderRadius.circular(12),
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
                selectedItemBuilder: (context) => [
                  for (final account in accountOptions)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          account.isOverall
                              ? Icons.dashboard_outlined
                              : Icons.business_outlined,
                          size: 16,
                        ),
                        const SizedBox(width: 6),
                        Text(account.name),
                      ],
                    ),
                ],
                items: [
                  for (final account in accountOptions)
                    DropdownMenuItem<BusinessAccount>(
                      value: account,
                      child: Text(account.name),
                    ),
                ],
                onChanged: accountOptions.length < 2
                    ? null
                    : (value) {
                        if (value != null) onAccountChanged(value);
                      },
              ),
            ),
          ),

          const SizedBox(width: 15),

          // SEARCH (hidden on narrower desktop widths to prevent overflow)
          if (screenWidth >= 1350)
            Container(
              width: 245,
              height: 43,
              decoration: BoxDecoration(
                color: const Color(0xFFFAFCFF),
                border: Border.all(color: const Color(0xFFDCE7F2)),
                borderRadius: BorderRadius.circular(13),
              ),
              child: const TextField(
                decoration: InputDecoration(
                  hintText: 'Search...',
                  prefixIcon: Icon(
                    Icons.search,
                    color: Color(0xFF164D80),
                    size: 22,
                  ),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ),

          const SizedBox(width: 15),

          // NOTIFICATION
          IconButton(
            onPressed: () {},
            icon: const Icon(Icons.notifications_outlined),
          ),

          const SizedBox(width: 10),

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
