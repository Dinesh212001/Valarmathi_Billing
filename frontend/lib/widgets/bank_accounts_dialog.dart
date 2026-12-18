import 'package:flutter/material.dart';
import '../services/lookups_service.dart';

/// Owner-only dialog to add / edit / delete the company bank accounts that
/// appear in the "Bank Account" drop-down of quotations and invoices.
/// Returns true when anything was changed (caller reloads its list).
Future<bool> showBankAccountsDialog(BuildContext context) async {
  final changed = await showDialog<bool>(
    context: context,
    builder: (_) => const _BankAccountsDialog(),
  );
  return changed ?? false;
}

class _BankAccountsDialog extends StatefulWidget {
  const _BankAccountsDialog();

  @override
  State<_BankAccountsDialog> createState() => _BankAccountsDialogState();
}

class _BankAccountsDialogState extends State<_BankAccountsDialog> {
  static const _types = ['Savings Account', 'Current Account', 'Overdraft Account'];

  List<BankAccountOption> banks = [];
  bool loading = true;
  bool changed = false;
  String? error;

  // form
  BankAccountOption? editing; // null + formOpen = new
  bool formOpen = false;
  bool saving = false;
  final bankName = TextEditingController();
  final holder = TextEditingController();
  final number = TextEditingController();
  final ifsc = TextEditingController();
  final branch = TextEditingController();
  String type = _types.first;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [bankName, holder, number, ifsc, branch]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    try {
      final list = await LookupsService.bankAccounts();
      if (!mounted) return;
      setState(() {
        banks = list;
        error = null;
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = e.toString();
        loading = false;
      });
    }
  }

  void _openForm(BankAccountOption? b) {
    setState(() {
      editing = b;
      formOpen = true;
      error = null;
      bankName.text = b?.bankName ?? '';
      holder.text = b?.accountHolderName ?? '';
      number.text = b?.accountNumber ?? '';
      ifsc.text = b?.ifscCode ?? '';
      branch.text = b?.branchName ?? '';
      type = _types.contains(b?.accountType) ? b!.accountType : _types.first;
    });
  }

  Future<void> _save() async {
    final item = BankAccountOption(
      id: editing?.id ?? '',
      bankName: bankName.text.trim(),
      accountHolderName: holder.text.trim(),
      accountNumber: number.text.trim(),
      ifscCode: ifsc.text.trim().toUpperCase(),
      branchName: branch.text.trim(),
      accountType: type,
    );
    if (item.bankName.isEmpty || item.accountHolderName.isEmpty || item.branchName.isEmpty) {
      setState(() => error = 'Bank name, account holder and branch are required');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      if (editing == null) {
        await LookupsService.createBank(item);
      } else {
        await LookupsService.updateBank(item);
      }
      changed = true;
      formOpen = false;
      saving = false;
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        saving = false;
        error = e.toString();
      });
    }
  }

  Future<void> _delete(BankAccountOption b) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete bank account?'),
        content: Text(b.label),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('No')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await LookupsService.deleteBank(b.id);
      changed = true;
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() => error = e.toString());
    }
  }

  InputDecoration _dec(String label) => InputDecoration(
        labelText: label,
        isDense: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      );

  Widget _form() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(editing == null ? 'Add bank account' : 'Edit bank account',
            style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        TextField(controller: bankName, decoration: _dec('Bank Name')),
        const SizedBox(height: 10),
        TextField(controller: holder, decoration: _dec('Account Holder Name')),
        const SizedBox(height: 10),
        TextField(
          controller: number,
          keyboardType: TextInputType.number,
          decoration: _dec('Account Number (9-18 digits)'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: ifsc,
          textCapitalization: TextCapitalization.characters,
          decoration: _dec('IFSC Code (e.g. SBIN0001234)'),
        ),
        const SizedBox(height: 10),
        TextField(controller: branch, decoration: _dec('Branch Name')),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          initialValue: type,
          isExpanded: true,
          decoration: _dec('Account Type'),
          items: _types.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
          onChanged: (v) => setState(() => type = v ?? _types.first),
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              onPressed: saving ? null : () => setState(() => formOpen = false),
              child: const Text('Back'),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: saving ? null : _save,
              child: Text(saving ? 'Saving...' : 'Save'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _list() {
    if (loading) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (banks.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('No bank accounts yet. Add one.'),
          ),
        for (final b in banks)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              title: Text('${b.bankName} - ${b.accountType}'),
              subtitle: Text(
                '${b.accountHolderName}\nA/c ${b.accountNumber} | IFSC ${b.ifscCode}\n${b.branchName}',
              ),
              isThreeLine: true,
              trailing: Wrap(
                children: [
                  IconButton(
                    tooltip: 'Edit',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => _openForm(b),
                  ),
                  IconButton(
                    tooltip: 'Delete',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _delete(b),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Manage Bank Accounts'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(error!, style: const TextStyle(color: Colors.red)),
                ),
              formOpen ? _form() : _list(),
            ],
          ),
        ),
      ),
      actions: formOpen
          ? null
          : [
              TextButton.icon(
                onPressed: () => _openForm(null),
                icon: const Icon(Icons.add),
                label: const Text('Add Bank'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, changed),
                child: const Text('Close'),
              ),
            ],
    );
  }
}
