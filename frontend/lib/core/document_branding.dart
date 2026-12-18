
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:shared_preferences/shared_preferences.dart';

import '../services/lookups_service.dart';

/// The "From" address used on every Quotation and Invoice. Saved in this
/// browser (SharedPreferences) so it is typed only once.
class DocumentBranding {
  DocumentBranding._();
  static final DocumentBranding instance = DocumentBranding._();

  static const _kFrom = 'doc_from_address';

  String fromAddress = '';
  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    try {
      final p = await SharedPreferences.getInstance();
      fromAddress = p.getString(_kFrom) ?? '';
    } catch (_) {}
    _loaded = true;
  }

  Future<void> save() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_kFrom, fromAddress);
    } catch (_) {}
  }
}

/// PDF pieces shared by Quotation and Invoice.
class DocumentPrint {
  DocumentPrint._();

  /// Company name + document title (left / right images are handled separately).
  static Future<pw.Widget> header(String title) async {
    final b = DocumentBranding.instance;
    await b.load();
    final center = pw.Column(
      children: [
        pw.Text(
          'VALARMATHI INDUSTRIES',
          style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 6),
        pw.Text(
          title,
          style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
        ),
      ],
    );
    return pw.Center(child: center);
  }

  /// "From" (Valarmathi) and "To" (customer / dealer) address blocks.
  static Future<pw.Widget?> fromTo({String to = ''}) async {
    final b = DocumentBranding.instance;
    await b.load();
    final from = b.fromAddress.trim();
    final toText = to.trim();
    if (from.isEmpty && toText.isEmpty) return null;
    pw.Widget block(String label, String text) => pw.Expanded(
          child: pw.Container(
            padding: const pw.EdgeInsets.all(6),
            decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.5)),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(label, style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 3),
                pw.Text(text.isEmpty ? '-' : text),
              ],
            ),
          ),
        );
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        block('From Address', from),
        pw.SizedBox(width: 10),
        block('To Address', toText),
      ],
    );
  }

  /// Selected bank details printed at the end of the document.
  static Future<pw.Widget?> bank(String bankAccountId) async {
    if (bankAccountId.isEmpty) return null;
    try {
      final list = await LookupsService.bankAccounts();
      final b = list.firstWhere((x) => x.id == bankAccountId);
      return pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.all(6),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(width: 0.5, color: PdfColors.grey700),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('BANK DETAILS', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 3),
            pw.Text('Bank: ${b.bankName}  |  Branch: ${b.branchName}'),
            pw.Text('Account Name: ${b.accountHolderName}'),
            pw.Text('Account No: ${b.accountNumber}  |  IFSC: ${b.ifscCode}  |  ${b.accountType}'),
          ],
        ),
      );
    } catch (_) {
      return null;
    }
  }
}

/// Form card: From address and an optional editable To address.
class DocumentBrandingCard extends StatefulWidget {
  /// When given, an editable "To Address" box bound to this controller is shown.
  final TextEditingController? toAddress;

  const DocumentBrandingCard({super.key, this.toAddress});

  @override
  State<DocumentBrandingCard> createState() => _DocumentBrandingCardState();
}

class _DocumentBrandingCardState extends State<DocumentBrandingCard> {
  final _from = TextEditingController();
  final _b = DocumentBranding.instance;

  @override
  void initState() {
    super.initState();
    _b.load().then((_) {
      if (!mounted) return;
      setState(() => _from.text = _b.fromAddress);
    });
  }

  @override
  void dispose() {
    _from.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextFormField(
          controller: _from,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'From Address (Valarmathi business address)',
            border: OutlineInputBorder(),
            helperText: 'Saved and used for every quotation / invoice. Editable.',
          ),
          onChanged: (v) {
            _b.fromAddress = v;
            _b.save();
          },
        ),
        if (widget.toAddress != null) ...[
          const SizedBox(height: 12),
          TextFormField(
            controller: widget.toAddress,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'To Address (customer / dealer delivery address)',
              border: OutlineInputBorder(),
              helperText: 'Filled from the Sales Order - you can edit it here.',
            ),
          ),
        ],
      ],
    );
  }
}
