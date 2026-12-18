import 'package:flutter/material.dart';

/// Business-account drop-down for Quotation / Invoice forms.
///  * Overall view  -> [locked] false: the user picks the account.
///  * One account   -> [locked] true : that account is shown and cannot be changed.
class AccountPicker extends StatelessWidget {
  final List<String> accounts;
  final String value; // '' = nothing chosen yet
  final bool locked;
  final ValueChanged<String> onChanged;

  const AccountPicker({
    super.key,
    required this.accounts,
    required this.value,
    required this.locked,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final current = accounts.contains(value) ? value : null;
    return DropdownButtonFormField<String>(
      key: ValueKey('account_${current ?? ''}_$locked'),
      initialValue: current,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: 'Account',
        helperText: locked
            ? 'Fixed to the account selected at the top'
            : 'Overall view: choose the business account',
        filled: true,
        fillColor: locked ? const Color(0xFFF1F3F5) : Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      hint: const Text('Select account'),
      items: accounts
          .map((a) => DropdownMenuItem(
                value: a,
                child: Text(a, overflow: TextOverflow.ellipsis),
              ))
          .toList(),
      onChanged: locked ? null : (v) => onChanged(v ?? ''),
    );
  }
}
