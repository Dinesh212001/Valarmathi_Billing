import 'package:flutter/material.dart';

/// "Save before print / PDF?" pop-up. Returns 'save', 'skip' or null (cancel).
Future<String?> askSaveBeforeOutput(BuildContext context, String what) {
  return showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text('Save this $what first?'),
      content: Text(
        'This $what is not saved yet. Payments (Paid / Partially Paid) are '
        'recorded only when you save.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(c, 'skip'),
          child: const Text("Don't save, only print"),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(c, 'save'),
          child: const Text('Save & continue'),
        ),
      ],
    ),
  );
}
