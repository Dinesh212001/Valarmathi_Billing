import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:file_picker/file_picker.dart';
import 'package:docx_dart/docx_dart.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../../core/network/api_client.dart';
import '../../models/auth/app_user.dart';
import '../../core/theme/app_colors.dart';
import '../../widgets/account_picker.dart';
import '../../widgets/bank_accounts_dialog.dart';
import '../../widgets/save_before_output_dialog.dart';
import '../../core/document_branding.dart';
import '../../services/invoices_service.dart';
import '../../services/lookups_service.dart';
import '../../services/sales_orders_service.dart';
import '../sales_orders/sales_orders_screen.dart';
import 'invoice_settings_screen.dart';

// =====================================================
// INVOICE LINE MODEL
// =====================================================

class InvoiceLine {
  String product;
  String hsnSac;
  int quantity;
  double rate;
  double discount;
  double gstRate;

  /// Advance already paid for this product (deducted from the product amount).
  double advance;

  /// Extra charge for this product, e.g. auto rent (added to the amount, no GST).
  double rent;

  /// Colour of the product (free text).
  String color;

  /// Free column the client uses for their own notes.
  String empty;

  InvoiceLine({
    required this.product,
    required this.hsnSac,
    required this.quantity,
    required this.rate,
    this.discount = 0,
    this.gstRate = 18,
    this.advance = 0,
    this.rent = 0,
    this.color = '',
    this.empty = '',
  });

  double get grossAmount => quantity * rate;

  double get taxableAmount => (quantity * rate - discount - advance)
      .clamp(0, double.infinity)
      .toDouble();

  double get gstAmount => taxableAmount * gstRate / 100;
  double get cgst => gstAmount / 2;
  double get sgst => gstAmount / 2;
  double get total => taxableAmount + gstAmount;

  /// Product amount after GST plus this line's rent.
  double get totalWithRent => total + rent;

  Map<String, dynamic> toJson() => {
    'advance': advance,
    'rent': rent,
    'color': color,
    'empty': empty,
    'product': product,
    'hsnSac': hsnSac,
    'quantity': quantity,
    'rate': rate,
    'discount': discount,
    'gstRate': gstRate,
  };

  factory InvoiceLine.fromJson(Map<String, dynamic> json) {
    return InvoiceLine(
      product: json['product']?.toString() ?? '',
      hsnSac: json['hsnSac']?.toString() ?? '',
      quantity: (json['quantity'] as num? ?? 1).toInt(),
      rate: (json['rate'] as num? ?? 0).toDouble(),
      discount: (json['discount'] as num? ?? 0).toDouble(),
      gstRate: (json['gstRate'] as num? ?? 18).toDouble(),
      advance: (json['advance'] as num? ?? 0).toDouble(),
      rent: (json['rent'] as num? ?? 0).toDouble(),
      color: json['color']?.toString() ?? '',
      empty: json['empty']?.toString() ?? '',
    );
  }
}

// =====================================================
// INVOICE MODEL
// =====================================================

class InvoiceRecord {
  /// Backend id (null until the invoice is saved on the server).
  int? id;
  /// Set when the user chose "Save & continue" on a PDF / Print: 'pdf' or 'print'.
  String? afterSave;
  bool afterSaveShowPrices = true;
  String invoiceNo;
  String salesOrderNo;
  String customer;
  String branch;
  /// Products already delivered (stock reduced in Inventory).
  bool delivered = false;
  String customerGstin;
  String billingAddress;
  String shippingAddress;
  String invoiceDate;
  String dueDate;
  String status;
  double additionalRent;
  double earlierAdvance;
  double paymentAmount;
  String paymentDate;
  String paymentMethod;
  String paymentAccount;
  String paymentNote;
  List<InvoiceLine> items;

  /// Business account chosen for a NEW invoice (taken from its Sales Order).
  int? accountId;

  /// Bank account (UUID) selected on the invoice.
  String bankAccountId = '';

  InvoiceRecord({
    required this.invoiceNo,
    required this.salesOrderNo,
    required this.customer,
    required this.branch,
    required this.customerGstin,
    required this.billingAddress,
    required this.shippingAddress,
    required this.invoiceDate,
    required this.dueDate,
    required this.status,
    required this.additionalRent,
    required this.earlierAdvance,
    required this.paymentAmount,
    required this.paymentDate,
    required this.paymentMethod,
    required this.paymentAccount,
    required this.paymentNote,
    required this.items,
  });

  double get subtotal => items.fold(0, (sum, item) => sum + item.taxableAmount);
  double get totalCgst => items.fold(0, (sum, item) => sum + item.cgst);
  double get totalSgst => items.fold(0, (sum, item) => sum + item.sgst);
  double get totalGst => totalCgst + totalSgst;
  double get lineRent => items.fold(0, (sum, item) => sum + item.rent);
  double get invoiceTotal => subtotal + totalGst + additionalRent + lineRent;

  double get payableAmount =>
      (invoiceTotal - earlierAdvance).clamp(0, double.infinity).toDouble();

  double get balanceAmount =>
      (payableAmount - paymentAmount).clamp(0, double.infinity).toDouble();

  Map<String, dynamic> toJson() => {
    'invoiceNo': invoiceNo,
    'salesOrderNo': salesOrderNo,
    'customer': customer,
    'branch': branch,
    'customerGstin': customerGstin,
    'billingAddress': billingAddress,
    'shippingAddress': shippingAddress,
    'invoiceDate': invoiceDate,
    'dueDate': dueDate,
    'status': status,
    'additionalRent': additionalRent,
    'earlierAdvance': earlierAdvance,
    'paymentAmount': paymentAmount,
    'paymentDate': paymentDate,
    'paymentMethod': paymentMethod,
    'paymentAccount': paymentAccount,
    'paymentNote': paymentNote,
    'items': items.map((e) => e.toJson()).toList(),
  };

  factory InvoiceRecord.fromJson(Map<String, dynamic> json) {
    return InvoiceRecord(
      invoiceNo: json['invoiceNo']?.toString() ?? '',
      salesOrderNo: json['salesOrderNo']?.toString() ?? '',
      customer: json['customer']?.toString() ?? '',
      branch: json['branch']?.toString() ?? '',
      customerGstin: json['customerGstin']?.toString() ?? '',
      billingAddress: json['billingAddress']?.toString() ?? '',
      shippingAddress: json['shippingAddress']?.toString() ?? '',
      invoiceDate: json['invoiceDate']?.toString() ?? '',
      dueDate: json['dueDate']?.toString() ?? '',
      status: json['status']?.toString() ?? 'Draft',
      additionalRent: (json['additionalRent'] as num? ?? 0).toDouble(),
      earlierAdvance: (json['earlierAdvance'] as num? ?? 0).toDouble(),
      paymentAmount: (json['paymentAmount'] as num? ?? 0).toDouble(),
      paymentDate: json['paymentDate']?.toString() ?? '',
      paymentMethod: json['paymentMethod']?.toString() ?? '',
      paymentAccount: json['paymentAccount']?.toString() ?? '',
      paymentNote: json['paymentNote']?.toString() ?? '',
      items: (json['items'] as List? ?? [])
          .whereType<Map>()
          .map((e) => InvoiceLine.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}

// =====================================================
// INVOICE SCREEN
// =====================================================

class InvoicesScreen extends StatefulWidget {
  final AppUser currentUser;

  /// Account name when one account is selected at the top; null = Overall view.
  final String? lockedAccount;

  const InvoicesScreen({
    super.key,
    required this.currentUser,
    this.lockedAccount,
  });

  @override
  State<InvoicesScreen> createState() => _InvoicesScreenState();
}

class _InvoicesScreenState extends State<InvoicesScreen> {
  final TextEditingController searchController = TextEditingController();

  List<SalesOrder> salesOrders = [];
  List<InvoiceRecord> invoices = [];

  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  String _money(double value) => '₹${value.toStringAsFixed(2)}';

  void _toast(String message, {bool ok = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: ok ? Colors.green : Colors.red,
      ),
    );
  }

  String _errorText(Object e, String fallback) =>
      e is ApiException ? e.message : fallback;

  /// Loads Sales Orders and Invoices of the selected account from the backend.
  Future<void> _loadData() async {
    try {
      salesOrders = await SalesOrdersService.fetchAll();
      invoices = await InvoicesService.fetchAll(salesOrders);
    } catch (e) {
      debugPrint('Invoice data loading error: $e');
      _toast(_errorText(e, 'Unable to load Invoices.'));
    }

    if (mounted) {
      setState(() => isLoading = false);
    }
  }

  List<InvoiceRecord> get filteredInvoices {
    final search = searchController.text.toLowerCase();

    return invoices.where((invoice) {
      return invoice.invoiceNo.toLowerCase().contains(search) ||
          invoice.salesOrderNo.toLowerCase().contains(search) ||
          invoice.customer.toLowerCase().contains(search);
    }).toList()..sort((a, b) => b.invoiceNo.compareTo(a.invoiceNo));
  }

  Future<void> _openForm({InvoiceRecord? existing}) async {
    final invoiceNumber = existing?.invoiceNo ?? 'Auto';

    if (!mounted) return;

    // Open Invoice form as a full page instead of a dialog.
    // Push the form on the ROOT navigator so it is not constrained
    // by any parent dialog or nested navigation container.
    final result = await Navigator.push<InvoiceRecord>(
      context,
      MaterialPageRoute<InvoiceRecord>(
        builder: (_) => InvoiceFormPage(
          salesOrders: List<SalesOrder>.from(salesOrders),
          existing: existing,
          invoiceNumber: invoiceNumber,
          currentUser: widget.currentUser,
          lockedAccount: widget.lockedAccount,
          onExport: (inv, {required asPdf, required showPrices}) =>
              _exportInvoice(inv, asPdf: asPdf, showPrices: showPrices),
          onPrint: (inv, {required showPrices}) => _exportInvoice(
            inv,
            asPdf: true,
            print: true,
            showPrices: showPrices,
          ),
        ),
      ),
    );

    if (result == null || !mounted) return;

    result.id = existing?.id;

    try {
      final saved = await InvoicesService.save(result, salesOrders);
      await _loadData();
      _toast('${saved.invoiceNo} saved successfully!', ok: true);
      if (result.afterSave != null) {
        await _exportInvoice(
          saved,
          asPdf: true,
          print: result.afterSave == 'print',
          showPrices: result.afterSaveShowPrices,
        );
      }
    } catch (e) {
      debugPrint('Invoice save error: $e');
      _toast(_errorText(e, 'Invoice save failed! Please try again.'));
    }
  }

  Future<void> _toggleDelivery(InvoiceRecord invoice) async {
    final mark = !invoice.delivered;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(mark ? 'Mark as Delivered?' : 'Undo delivery?'),
        content: Text(mark
            ? 'The products of ${invoice.invoiceNo} will be reduced from Inventory.'
            : 'The products of ${invoice.invoiceNo} will be added back to Inventory.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(mark ? 'Mark Delivered' : 'Undo'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    try {
      await InvoicesService.setDelivered(invoice, delivered: mark);
      await _loadData();
      _toast(mark ? '${invoice.invoiceNo} delivered. Stock reduced.' : 'Delivery undone. Stock added back.', ok: true);
    } catch (e) {
      debugPrint('Invoice delivery error: $e');
      _toast(_errorText(e, 'Could not update delivery.'));
    }
  }

  Future<void> _deleteInvoice(InvoiceRecord invoice) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Invoice?'),
        content: Text('Delete ${invoice.invoiceNo} permanently?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    try {
      await InvoicesService.delete(invoice);
      await _loadData();
      _toast('${invoice.invoiceNo} deleted successfully.', ok: true);
    } catch (e) {
      debugPrint('Invoice delete error: $e');
      _toast(_errorText(e, 'Invoice delete failed!'));
    }
  }

  // =====================================================
  // PDF / WORD EXPORT - PRESERVED
  // =====================================================

  Future<String?> _chooseInvoicePageSize() async {
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Choose invoice page size'),
        content: const Text('Select the paper size for your invoice PDF.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 'A4'),
            child: const Text('A4'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, 'A3'),
            child: const Text('A3'),
          ),
        ],
      ),
    );
  }

  Future<void> _exportInvoice(
    InvoiceRecord invoice, {
    required bool asPdf,
    bool print = false,
    bool showPrices = true,
  }) async {
    try {
      Uint8List bytes;

      if (asPdf) {
        final selectedPageSize = await _chooseInvoicePageSize();
        if (selectedPageSize == null || !mounted) return;

        final isA3 = selectedPageSize == 'A3';
        final pageFormat = isA3 ? PdfPageFormat.a3 : PdfPageFormat.a4;
        final fontSize = 10.0;
        final smallFont = 10.0;
        final lineColor = const PdfColor.fromInt(0xFF222222);

        // Keep the existing configured Murugan image, company logo and
        // company details. Reuse the selected bank account details as well.
        // Resolve the selected business account name for this invoice.
        // All three accounts share the same company address, mobile and GSTIN.
        var selectedAccountName = invoice.branch.trim();
        for (final account in widget.currentUser.accounts) {
          if (invoice.accountId != null && account.id == invoice.accountId) {
            selectedAccountName = account.name;
            break;
          }
        }
        if (selectedAccountName.isEmpty) {
          selectedAccountName = 'VALARMATHI INDUSTRIES';
        }

        // GSTIN / address / mobile of the SELECTED account (Settings > Business Accounts).
        final accountProfile =
            await LookupsService.accountProfileByName(selectedAccountName);
        final companyBlock = (accountProfile ??
                AccountProfile(id: 0, code: '', name: selectedAccountName))
            .headerText(
          defaultAddress:
              '44C-3, NORTH EXTENSION, AMMAPET SALEM\n-636003 TAMILNADU INDIA',
          defaultMobile: 'Mobile: 9843076288, 8072697398',
          defaultGstin: '33JIYPS4565R1ZP',
        );

        final prefs = await SharedPreferences.getInstance();
        final muruganBase64 =
            prefs.getString(InvoiceSettingsScreen.muruganImageKey);
        final logoBase64 =
            prefs.getString(InvoiceSettingsScreen.companyLogoKey);

        Uint8List? muruganBytes;
        Uint8List? logoBytes;
        try {
          if (muruganBase64 != null && muruganBase64.isNotEmpty) {
            muruganBytes = base64Decode(muruganBase64);
          }
          if (logoBase64 != null && logoBase64.isNotEmpty) {
            logoBytes = base64Decode(logoBase64);
          }
        } catch (error) {
          debugPrint('Invoice header image decode error: $error');
        }

        // Read the exact bank account selected on the invoice form.
        BankAccountOption? selectedBank;
        final availableBankAccounts = await LookupsService.bankAccounts();
        for (final bank in availableBankAccounts) {
          if (bank.id == invoice.bankAccountId) {
            selectedBank = bank;
            break;
          }
        }
        // Older invoices may not have a bank_account_id saved. In that case,
        // match the bank holder to the selected business account name.
        if (selectedBank == null) {
          for (final bank in availableBankAccounts) {
            if (bank.accountHolderName.trim().toLowerCase() ==
                selectedAccountName.trim().toLowerCase()) {
              selectedBank = bank;
              break;
            }
          }
        }
        final calibriRegular = pw.Font.ttf(
          await rootBundle.load('assets/fonts/calibri.ttf'),
        );
        final calibriBold = pw.Font.ttf(
          await rootBundle.load('assets/fonts/calibrib.ttf'),
        );
        final pdfTheme = pw.ThemeData.withFont(
          base: calibriRegular,
          bold: calibriBold,
          fontFallback: [calibriRegular],
        );
        // Set the theme on the document and page so PDF widgets do not fall
        // back to the built-in Helvetica fonts.
        final pdfDocument = pw.Document(theme: pdfTheme);
        final headerImageSize = isA3 ? 70.0 : 58.0;

        String amountInWords(double amount) {
          const ones = [
            '', 'One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven',
            'Eight', 'Nine', 'Ten', 'Eleven', 'Twelve', 'Thirteen',
            'Fourteen', 'Fifteen', 'Sixteen', 'Seventeen', 'Eighteen',
            'Nineteen'
          ];
          const tens = [
            '', '', 'Twenty', 'Thirty', 'Forty', 'Fifty', 'Sixty',
            'Seventy', 'Eighty', 'Ninety'
          ];

          String underThousand(int n) {
            if (n == 0) return '';
            if (n < 20) return ones[n];
            if (n < 100) {
              return '${tens[n ~/ 10]}${n % 10 == 0 ? '' : ' ${ones[n % 10]}'}';
            }
            return '${ones[n ~/ 100]} Hundred${n % 100 == 0 ? '' : ' ${underThousand(n % 100)}'}';
          }

          String indianNumber(int n) {
            if (n == 0) return 'Zero';
            final parts = <String>[];
            final crore = n ~/ 10000000;
            n %= 10000000;
            final lakh = n ~/ 100000;
            n %= 100000;
            final thousand = n ~/ 1000;
            n %= 1000;
            if (crore > 0) parts.add('${underThousand(crore)} Crore');
            if (lakh > 0) parts.add('${underThousand(lakh)} Lakh');
            if (thousand > 0) parts.add('${underThousand(thousand)} Thousand');
            if (n > 0) parts.add(underThousand(n));
            return parts.join(' ');
          }

          final rounded = (amount * 100).round();
          final rupees = rounded ~/ 100;
          final paise = rounded % 100;
          final rupeeText = '${indianNumber(rupees)} Rupees';
          return paise == 0
              ? '$rupeeText Only'
              : '$rupeeText and ${indianNumber(paise)} Paise Only';
        }

        pw.Widget cell(
          String text, {
          bool bold = false,
          double? size,
          pw.Alignment alignment = pw.Alignment.centerLeft,
          pw.EdgeInsets padding = const pw.EdgeInsets.symmetric(
            horizontal: 4,
            vertical: 3,
          ),
        }) {
          return pw.Container(
            alignment: alignment,
            padding: padding,
            child: pw.Text(
              text,
              style: pw.TextStyle(
                fontSize: size ?? fontSize,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
            ),
          );
        }

        // A separate bordered reference field with a label at the top and
        // an empty value area underneath, as on the original printed invoice.
        pw.Widget referenceCell(String label, String value) {
          return pw.Container(
            constraints: const pw.BoxConstraints(minHeight: 35),
            padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(label, style: const pw.TextStyle(fontSize: 10)),
                pw.SizedBox(height: 9),
                pw.Text(value, style: const pw.TextStyle(fontSize: 10)),
              ],
            ),
          );
        }

        pw.Widget borderedTable({
          required List<double> widths,
          required List<pw.TableRow> rows,
        }) {
          return pw.Table(
            border: pw.TableBorder.all(color: lineColor, width: 0.55),
            columnWidths: {
              for (var i = 0; i < widths.length; i++)
                i: pw.FlexColumnWidth(widths[i]),
            },
            children: rows,
          );
        }

        final address = invoice.shippingAddress.trim().isNotEmpty
            ? invoice.shippingAddress.trim()
            : invoice.billingAddress.trim();

        final productHeaders = showPrices
            ? [
                'S.No',
                'HSN/SAC',
                'Item Description',
                'Color',
                'Qty',
                'Rate / Item',
                'Disc%',
                'CGST (Rs.)',
                'SGST (Rs.)',
                'Tax',
                'Total',
              ]
            : ['S.No', 'HSN/SAC', 'Item Description', 'Color', 'Qty'];

        final productRows = <pw.TableRow>[
          pw.TableRow(
            decoration: const pw.BoxDecoration(
              color: PdfColor.fromInt(0xFFE9ECEF),
            ),
            children: productHeaders
                .map((h) => cell(h, bold: true, size: smallFont,
                    alignment: pw.Alignment.center))
                .toList(),
          ),
          ...invoice.items.asMap().entries.map((entry) {
            final index = entry.key;
            final item = entry.value;
            final values = showPrices
                ? [
                    '${index + 1}',
                    item.hsnSac,
                    item.product,
                    item.color,
                    '${item.quantity}\n(Pc)',
                    item.rate.toStringAsFixed(2),
                    item.discount.toStringAsFixed(2),
                    'Rs. ${item.cgst.toStringAsFixed(2)}\n(${item.gstRate / 2}%)',
                    'Rs. ${item.sgst.toStringAsFixed(2)}\n(${item.gstRate / 2}%)',
                    '${item.gstAmount.toStringAsFixed(2)}\n(${item.gstRate.toStringAsFixed(0)}%)',
                    item.totalWithRent.toStringAsFixed(2),
                  ]
                : [
                    '${index + 1}',
                    item.hsnSac,
                    item.product,
                    item.color,
                    '${item.quantity}',
                  ];
            return pw.TableRow(
              children: values
                  .map((v) => cell(
                        v,
                        size: smallFont,
                        alignment: v == item.product
                            ? pw.Alignment.centerLeft
                            : pw.Alignment.center,
                      ))
                  .toList(),
            );
          }),
        ];

        final totalQty = invoice.items.fold<int>(
          0,
          (sum, item) => sum + item.quantity,
        );

        pw.Widget totalRow(String label, double value, {bool bold = false}) {
          return pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Expanded(
                  child: pw.Text(
                    label,
                    style: pw.TextStyle(
                      fontSize: smallFont,
                      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
                    ),
                  ),
                ),
                pw.Text(
                  'Rs. ${value.toStringAsFixed(2)}',
                  style: pw.TextStyle(
                    fontSize: smallFont,
                    fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
                  ),
                ),
              ],
            ),
          );
        }

        final content = <pw.Widget>[
          pw.Center(
            child: pw.Text(
              'TAX INVOICE',
              style: pw.TextStyle(fontSize: isA3 ? 10 : 8, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.SizedBox(height: 5),
          pw.Container(
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: lineColor, width: 0.8),
            ),
            padding: const pw.EdgeInsets.all(5),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                // Company header: logo - centered business details - Murugan image,
                // matching the proportions of the supplied original bill.
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.SizedBox(
                      width: isA3 ? 96 : 82,
                      height: isA3 ? 96 : 82,
                      child: pw.Center(
                        child: muruganBytes == null
                            ? pw.SizedBox()
                            : pw.Image(
                                pw.MemoryImage(muruganBytes),
                                width: isA3 ? 96 : 82,
                                height: isA3 ? 96 : 82,
                                fit: pw.BoxFit.contain,
                              ),
                      ),
                    ),
                    pw.Expanded(
                      child: pw.Column(
                        mainAxisSize: pw.MainAxisSize.min,
                        children: [
                          pw.Text(
                            selectedAccountName.toUpperCase(),
                            textAlign: pw.TextAlign.center,
                            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
                          ),
                          pw.SizedBox(height: 2),
                          pw.Text(
                            companyBlock,
                            textAlign: pw.TextAlign.center,
                            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                    pw.SizedBox(
                      width: isA3 ? 112 : 96,
                      height: isA3 ? 112 : 96,
                      child: pw.Center(
                        child: logoBytes == null
                            ? pw.SizedBox()
                            : pw.Image(
                                pw.MemoryImage(logoBytes),
                                width: isA3 ? 112 : 96,
                                height: isA3 ? 112 : 96,
                                fit: pw.BoxFit.contain,
                              ),
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 4),

                // Original invoice structure: customer block on the left and
                // invoice / dispatch reference boxes on the right.
                borderedTable(
                  widths: const [1.25, 2.75],
                  rows: [
                    pw.TableRow(children: [
                      cell(
                        'TO:\n${invoice.customer}\n$address\n'
                        'MOBILE: \n'
                        'GSTIN: ${invoice.customerGstin}',
                        size: 10,
                        padding: const pw.EdgeInsets.all(4),
                      ),
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                        children: [
                          borderedTable(
                            widths: const [1, 1, 1, 1],
                            rows: [
                              pw.TableRow(children: [
                                referenceCell('INVOICE NO', invoice.invoiceNo),
                                referenceCell('INVOICE DATE', invoice.invoiceDate),
                                referenceCell('EWAY BILL NO', ''),
                                referenceCell('EWAY BILL DATED', ''),
                              ]),
                              pw.TableRow(children: [
                                referenceCell('PO NO', ''),
                                referenceCell('PO DATED', ''),
                                referenceCell('DISPATCHED THRU', ''),
                                referenceCell('VEHICLE NUMBER', ''),
                              ]),
                            ],
                          ),
                          borderedTable(
                            widths: const [1, 1],
                            rows: [
                              pw.TableRow(children: [
                                referenceCell('LR NO', ''),
                                referenceCell('LR DATE', ''),
                              ]),
                            ],
                          ),
                        ],
                      ),
                    ]),
                  ],
                ),
                pw.SizedBox(height: 3),

                borderedTable(
                  widths: showPrices
                      ? const [0.35, 0.75, 2.2, 0.55, 0.85, 0.55, 0.75, 0.75, 0.65, 0.85]
                      : const [0.4, 0.9, 3.0, 0.7],
                  rows: productRows,
                ),
                pw.Container(
                  alignment: pw.Alignment.centerRight,
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  child: pw.Text(
                    'Qty: $totalQty',
                    style: pw.TextStyle(
                      fontSize: 12,
                      fontWeight: pw.FontWeight.normal,
                    ),
                  ),
                ),

                // Open writing area between the item table and tax summary,
                // matching the large blank section on the original paper bill.
                pw.SizedBox(height: isA3 ? 95 : 65),

                if (showPrices) ...[
                  () {
                    final gstGroups = <double, List<InvoiceLine>>{};
                    for (final item in invoice.items) {
                      gstGroups.putIfAbsent(item.gstRate, () => []).add(item);
                    }

                    // Single continuous tax grid. Header has four merged
                    // sections; the GST data row has the CGST/SGST subcolumns.
                    final hasGstTax = invoice.items.any(
                      (item) =>
                          item.gstRate > 0 &&
                          (item.cgst.abs() > 0 || item.sgst.abs() > 0),
                    );

                    pw.Widget taxCell(
                      String text, {
                      bool bold = false,
                      pw.Alignment alignment = pw.Alignment.centerLeft,
                      bool rightLine = true,
                    }) {
                      return pw.Container(
                        constraints: const pw.BoxConstraints(minHeight: 29),
                        alignment: alignment,
                        padding: const pw.EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 4,
                        ),
                        decoration: pw.BoxDecoration(
                          border: pw.Border(
                            right: rightLine
                                ? pw.BorderSide(color: lineColor, width: 0.55)
                                : pw.BorderSide.none,
                          ),
                        ),
                        child: pw.Text(
                          text,
                          textAlign: alignment == pw.Alignment.center
                              ? pw.TextAlign.center
                              : alignment == pw.Alignment.centerRight
                                  ? pw.TextAlign.right
                                  : pw.TextAlign.left,
                          style: pw.TextStyle(
                            fontSize: smallFont,
                            fontWeight:
                                bold ? pw.FontWeight.bold : pw.FontWeight.normal,
                          ),
                        ),
                      );
                    }

                    pw.Widget taxGridRow(
                      List<pw.Widget> cells,
                      List<double> widths, {
                      bool bottomLine = true,
                    }) {
                      return pw.Container(
                        decoration: pw.BoxDecoration(
                          border: pw.Border(
                            bottom: bottomLine
                                ? pw.BorderSide(color: lineColor, width: 0.55)
                                : pw.BorderSide.none,
                          ),
                        ),
                        child: pw.Row(
                          // Do not stretch a Row vertically inside the
                          // unbounded-height tax Column. Let each cell take
                          // its natural height to avoid infinite constraints.
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            for (var i = 0; i < cells.length; i++)
                              pw.Expanded(
                                flex: (widths[i] * 100).round(),
                                child: cells[i],
                              ),
                          ],
                        ),
                      );
                    }

                    const detailWidths = <double>[
                      0.85, 1.15, 0.55, 0.90, 0.55, 0.90, 1.60,
                    ];

                    final taxGrid = pw.Container(
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(color: lineColor, width: 0.55),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                        children: [
                          taxGridRow(
                            [
                              taxCell(
                                'Type',
                                bold: true,
                                alignment: pw.Alignment.center,
                              ),
                              taxCell(
                                'Gross Amt',
                                bold: true,
                                alignment: pw.Alignment.center,
                              ),
                              taxCell(
                                'Tax Details',
                                bold: true,
                                alignment: pw.Alignment.center,
                              ),
                              taxCell(
                                'Taxable Amount',
                                bold: true,
                                alignment: pw.Alignment.center,
                                rightLine: false,
                              ),
                            ],
                            const [0.85, 1.15, 2.90, 1.60],
                          ),
                          ...gstGroups.entries.map((entry) {
                            final rate = entry.key;
                            final items = entry.value;
                            final gross = items.fold<double>(
                              0,
                              (sum, item) => sum + item.grossAmount,
                            );
                            final taxable = items.fold<double>(
                              0,
                              (sum, item) => sum + item.taxableAmount,
                            );
                            final cgst = items.fold<double>(
                              0,
                              (sum, item) => sum + item.cgst,
                            );
                            final sgst = items.fold<double>(
                              0,
                              (sum, item) => sum + item.sgst,
                            );

                            return taxGridRow(
                              [
                                taxCell('GST ${rate.toStringAsFixed(0)}%'),
                                taxCell(
                                  'Rs. ${gross.toStringAsFixed(2)}',
                                  alignment: pw.Alignment.centerRight,
                                ),
                                taxCell('CGST ${(rate / 2).toStringAsFixed(0)}%'),
                                taxCell(
                                  cgst.toStringAsFixed(2),
                                  alignment: pw.Alignment.centerRight,
                                ),
                                taxCell('SGST ${(rate / 2).toStringAsFixed(0)}%'),
                                taxCell(
                                  sgst.toStringAsFixed(2),
                                  alignment: pw.Alignment.centerRight,
                                ),
                                taxCell(
                                  'Rs. ${taxable.toStringAsFixed(2)}',
                                  alignment: pw.Alignment.centerRight,
                                  rightLine: false,
                                ),
                              ],
                              detailWidths,
                            );
                          }),
                          taxGridRow(
                            [
                              taxCell('Total:', bold: true),
                              taxCell(
                                'Rs. ${invoice.items.fold<double>(0, (sum, item) => sum + item.grossAmount).toStringAsFixed(2)}',
                                bold: true,
                              ),
                              taxCell('Final Amount:', bold: true),
                              taxCell(
                                'Rs. ${invoice.items.fold<double>(0, (sum, item) => sum + item.taxableAmount).toStringAsFixed(2)}',
                                bold: true,
                                alignment: pw.Alignment.centerRight,
                                rightLine: false,
                              ),
                            ],
                            const [0.85, 1.15, 2.90, 1.60],
                            bottomLine: false,
                          ),
                        ],
                      ),
                    );

                    final taxTable = taxGrid;

                    // Lower invoice section: one continuous bordered box,
                    // matching the supplied paper invoice layout.
                    final totalsSummary = pw.Container(
                      padding: const pw.EdgeInsets.fromLTRB(7, 5, 7, 5),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                        children: [
                          pw.Row(
                            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Expanded(child: cell('Subtotal', size: smallFont)),
                              cell(
                                'Rs. ${invoice.subtotal.toStringAsFixed(2)}',
                                size: smallFont,
                                alignment: pw.Alignment.centerRight,
                              ),
                            ],
                          ),
                          pw.Row(
                            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Expanded(child: cell('ADDITIONAL RENT', size: smallFont)),
                              cell(
                                'Rs. ${(invoice.lineRent + invoice.additionalRent).toStringAsFixed(2)}',
                                size: smallFont,
                                alignment: pw.Alignment.centerRight,
                              ),
                            ],
                          ),
                          pw.Row(
                            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Expanded(child: cell('Total:', bold: true, size: 14)),
                              cell(
                                'Rs. ${invoice.payableAmount.toStringAsFixed(2)}',
                                bold: true,
                                size: 14,
                                alignment: pw.Alignment.centerRight,
                              ),
                            ],
                          ),
                        ],
                      ),
                    );

                    final bankDetails = selectedBank == null
                        ? 'A/c Holder Name: Not selected\n'
                            'Bank Name: Not selected\n'
                            'A/c No: Not selected\n'
                            'Branch: Not selected\n'
                            'IFSC Code: Not selected'
                        : 'A/c Holder Name: ${selectedBank.accountHolderName}\n'
                            'Bank Name: ${selectedBank.bankName}\n'
                            'A/c No: ${selectedBank.accountNumber}\n'
                            'Branch: ${selectedBank.branchName}\n'
                            'IFSC Code: ${selectedBank.ifscCode}';

                    pw.Widget bankDetailRow(String label, String value) {
                      return pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(vertical: 1.2),
                        child: pw.Row(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.SizedBox(
                              width: 105,
                              child: pw.Text(
                                label,
                                style: pw.TextStyle(fontSize: smallFont),
                              ),
                            ),
                            pw.SizedBox(
                              width: 10,
                              child: pw.Text(
                                ':',
                                style: pw.TextStyle(fontSize: smallFont),
                              ),
                            ),
                            pw.Expanded(
                              child: pw.Text(
                                value,
                                style: pw.TextStyle(
                                  fontSize: smallFont,
                                  fontWeight: pw.FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    return pw.Container(
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(color: lineColor, width: 0.65),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                        children: [
                          // GST breakdown on the left and totals on the right.
                          pw.Row(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Expanded(flex: 7, child: taxTable),
                              pw.Expanded(
                                flex: 3,
                                child: pw.Container(
                                  decoration: pw.BoxDecoration(
                                    border: pw.Border(
                                      left: pw.BorderSide(
                                        color: lineColor,
                                        width: 0.65,
                                      ),
                                    ),
                                  ),
                                  child: totalsSummary,
                                ),
                              ),
                            ],
                          ),
                          // Amount in words occupies the full width.
                          pw.Container(
                            width: double.infinity,
                            decoration: pw.BoxDecoration(
                              border: pw.Border(
                                top: pw.BorderSide(color: lineColor, width: 0.65),
                              ),
                            ),
                            padding: const pw.EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 5,
                            ),
                            child: cell(
                              'Amount in Words: ${amountInWords(invoice.payableAmount)}',
                              size: smallFont,
                            ),
                          ),
                          // Bank details and authorised signatory.
                          pw.Container(
                            decoration: pw.BoxDecoration(
                              border: pw.Border(
                                top: pw.BorderSide(color: lineColor, width: 0.65),
                              ),
                            ),
                            child: pw.Row(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: [
                                pw.Expanded(
                                  flex: 65,
                                  child: pw.Padding(
                                    padding: const pw.EdgeInsets.all(6),
                                    child: pw.Column(
                                      crossAxisAlignment:
                                          pw.CrossAxisAlignment.start,
                                      mainAxisSize: pw.MainAxisSize.min,
                                      children: [
                                        bankDetailRow(
                                          'A/c Holder\'s Name',
                                          selectedBank?.accountHolderName ??
                                              'Not selected',
                                        ),
                                        bankDetailRow(
                                          'Bank Name',
                                          selectedBank?.bankName ?? 'Not selected',
                                        ),
                                        bankDetailRow(
                                          'A/c No',
                                          selectedBank?.accountNumber ?? 'Not selected',
                                        ),
                                        bankDetailRow(
                                          'Branch',
                                          selectedBank?.branchName ?? 'Not selected',
                                        ),
                                        bankDetailRow(
                                          'IFSC Code',
                                          selectedBank?.ifscCode ?? 'Not selected',
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                pw.Expanded(
                                  flex: 35,
                                  child: pw.Container(
                                    decoration: pw.BoxDecoration(
                                      border: pw.Border(
                                        left: pw.BorderSide(
                                          color: lineColor,
                                          width: 0.65,
                                        ),
                                      ),
                                    ),
                                    alignment: pw.Alignment.center,
                                    padding: const pw.EdgeInsets.all(6),
                                    child: pw.Column(
                                      mainAxisSize: pw.MainAxisSize.min,
                                      crossAxisAlignment:
                                          pw.CrossAxisAlignment.center,
                                      children: [
                                        pw.Text(
                                          'For $selectedAccountName',
                                          textAlign: pw.TextAlign.center,
                                          style: pw.TextStyle(
                                            fontSize: smallFont,
                                            fontWeight: pw.FontWeight.bold,
                                          ),
                                        ),
                                        pw.SizedBox(height: 22),
                                        pw.Text(
                                          'Authorized Signatory',
                                          textAlign: pw.TextAlign.center,
                                          style: pw.TextStyle(
                                            fontSize: smallFont,
                                            fontWeight: pw.FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Terms and conditions in a full-width bordered row.
                          pw.Container(
                            decoration: pw.BoxDecoration(
                              border: pw.Border(
                                top: pw.BorderSide(color: lineColor, width: 0.65),
                              ),
                            ),
                            padding: const pw.EdgeInsets.fromLTRB(6, 5, 6, 7),
                            child: cell(
                              'Terms and Conditions:\n\n'
                              '1. Goods once delivered cannot be taken back.\n\n'
                              '2. Interest @24% p.a. will be charged if payment is not made within the stipulated time.',
                              size: smallFont,
                            ),
                          ),
                          // Leave one full blank line after Terms and Conditions.
                          pw.SizedBox(height: 10),
                          // Print the composition-tax declaration only when
                          // no GST tax is charged; otherwise print the usual
                          // thank-you message in black, using the PDF Calibri
                          // theme font.
                          pw.Container(
                            decoration: pw.BoxDecoration(
                              border: pw.Border(
                                top: pw.BorderSide(color: lineColor, width: 0.65),
                              ),
                            ),
                            alignment: pw.Alignment.center,
                            padding: const pw.EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 7,
                            ),
                            child: pw.Text(
                              hasGstTax
                                  ? 'Thanks for doing business with us !!'
                                  : 'UNDER COMPOSITION TAXABLE PERSON NOT ELIGIBLE TO COLLECT TAX ON SUPPLIERS',
                              textAlign: pw.TextAlign.center,
                              style: pw.TextStyle(
                                fontSize: smallFont,
                                fontWeight: pw.FontWeight.bold,
                                color: hasGstTax ? PdfColors.black : PdfColors.red,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }(),
                ],
              ],
            ),
          ),
        ];



        pdfDocument.addPage(
          pw.MultiPage(
            pageFormat: pageFormat,
            theme: pdfTheme,
            margin: const pw.EdgeInsets.fromLTRB(22, 18, 22, 18),
            build: (_) => content,
          ),
        );

        bytes = await pdfDocument.save();

        if (print) {
          await Printing.layoutPdf(onLayout: (_) async => bytes);
          return;
        }
      } else {
        // Word export remains unchanged.
        final document = loadDocxDocument();

        document.addHeading(text: 'VALARMATHI INDUSTRIES', level: 1);
        document.addHeading(text: 'GST TAX INVOICE', level: 2);

        void addLine(String label, String value) {
          document.addParagraph(text: '$label: $value');
        }

        document.addHeading(text: 'INVOICE DETAILS', level: 2);
        addLine('Invoice Number', invoice.invoiceNo);
        addLine('Sales Order Number', invoice.salesOrderNo);
        addLine('Branch', invoice.branch);
        addLine('Invoice Date', invoice.invoiceDate);
        addLine('Due Date', invoice.dueDate);

        document.addHeading(text: 'CUSTOMER DETAILS', level: 2);
        addLine('Customer', invoice.customer);
        addLine('Customer GSTIN', invoice.customerGstin);
        addLine('Billing Address', invoice.billingAddress);
        addLine('Shipping Address', invoice.shippingAddress);

        document.addHeading(text: 'PRODUCT DETAILS', level: 2);
        for (final item in invoice.items) {
          addLine(
            item.product,
            '${item.color} | ${item.hsnSac} | ${item.quantity} | '
            'Rs. ${item.rate.toStringAsFixed(2)} | '
            'Rs. ${item.discount.toStringAsFixed(2)} | '
            '${item.gstRate}% | '
            'Rs. ${item.cgst.toStringAsFixed(2)} | '
            'Rs. ${item.sgst.toStringAsFixed(2)} | '
            'Advance Rs. ${item.advance.toStringAsFixed(2)} | '
            'Rent Rs. ${item.rent.toStringAsFixed(2)} | '
            '${item.empty} | '
            'Rs. ${item.totalWithRent.toStringAsFixed(2)}',
          );
        }

        document.addHeading(text: 'INVOICE SUMMARY', level: 2);
        addLine('Subtotal', 'Rs. ${invoice.subtotal.toStringAsFixed(2)}');
        addLine('CGST', 'Rs. ${invoice.totalCgst.toStringAsFixed(2)}');
        addLine('SGST', 'Rs. ${invoice.totalSgst.toStringAsFixed(2)}');
        addLine('Total GST', 'Rs. ${invoice.totalGst.toStringAsFixed(2)}');
        addLine('Product Rent', 'Rs. ${invoice.lineRent.toStringAsFixed(2)}');
        addLine('Additional Rent', 'Rs. ${invoice.additionalRent.toStringAsFixed(2)}');
        addLine('Invoice Total', 'Rs. ${invoice.invoiceTotal.toStringAsFixed(2)}');
        addLine('Earlier Advance', 'Rs. ${invoice.earlierAdvance.toStringAsFixed(2)}');
        addLine('Payable Amount', 'Rs. ${invoice.payableAmount.toStringAsFixed(2)}');
        addLine('Payment Received', 'Rs. ${invoice.paymentAmount.toStringAsFixed(2)}');
        addLine('Balance Amount', 'Rs. ${invoice.balanceAmount.toStringAsFixed(2)}');

        document.addHeading(text: 'PAYMENT DETAILS', level: 2);
        addLine('Payment Date', invoice.paymentDate);
        addLine('Payment Method', invoice.paymentMethod);
        addLine('Payment Account', invoice.paymentAccount);
        addLine('Payment Note', invoice.paymentNote);
        addLine('Status', invoice.status);

        final builder = BytesBuilder();
        document.save(builder);
        bytes = builder.takeBytes();
      }

      final extension = asPdf ? 'pdf' : 'docx';
      final mimeType = asPdf
          ? 'application/pdf'
          : 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';

      final savedFile = await FilePicker.saveFile(
        dialogTitle: 'Save ${invoice.invoiceNo}',
        fileName: '${invoice.invoiceNo}.$extension',
        bytes: bytes,
        mimeType: mimeType,
      );

      if (!mounted) return;

      if (savedFile != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${invoice.invoiceNo}.$extension saved successfully.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e, stackTrace) {
      debugPrint('Invoice export error: $e');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Export failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showDetails(InvoiceRecord invoice) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Tax Invoice - ${invoice.invoiceNo}'),
        content: SizedBox(
          width: (MediaQuery.of(context).size.width * 0.9).clamp(260.0, 560.0).toDouble(),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Sales Order: ${invoice.salesOrderNo}'),
                Text('Customer: ${invoice.customer}'),
                Text('Branch: ${invoice.branch}'),
                Text('Customer GSTIN: ${invoice.customerGstin}'),
                Text('Invoice Date: ${invoice.invoiceDate}'),
                Text('Due Date: ${invoice.dueDate}'),
                const Divider(),
                const Text(
                  'Billing Address',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(invoice.billingAddress),
                const SizedBox(height: 8),
                const Text(
                  'Shipping Address',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(invoice.shippingAddress),
                const Divider(),
                const Text(
                  'Products',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                ...invoice.items.map(
                  (item) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      '${item.product} | HSN: ${item.hsnSac}\n'
                      'Qty: ${item.quantity} | Rate: ${_money(item.rate)}\n'
                      'Discount: ${_money(item.discount)} | '
                      'GST: ${item.gstRate}%\n'
                      'CGST: ${_money(item.cgst)} | '
                      'SGST: ${_money(item.sgst)}\n'
                      'Item Total: ${_money(item.totalWithRent)}',
                    ),
                  ),
                ),
                const Divider(),
                _detailRow('Subtotal', invoice.subtotal),
                _detailRow('CGST', invoice.totalCgst),
                _detailRow('SGST', invoice.totalSgst),
                _detailRow('Additional Rent', invoice.additionalRent),
                _detailRow('Invoice Total', invoice.invoiceTotal),
                _detailRow('Earlier Advance', -invoice.earlierAdvance),
                _detailRow('Payable Amount', invoice.payableAmount),
                _detailRow('Payment Received', invoice.paymentAmount),
                _detailRow('Balance Amount', invoice.balanceAmount),
                const Divider(),
                _labelValue('Payment Date', invoice.paymentDate),
                _labelValue('Payment Method', invoice.paymentMethod),
                _labelValue('Payment Account', invoice.paymentAccount),
                _labelValue('Payment Note', invoice.paymentNote),
                _labelValue('Status', invoice.status),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _labelValue(String label, String value) {
    return RichText(
      text: TextSpan(
        style: const TextStyle(color: AppColors.textPrimary, fontSize: 14),
        children: [
          TextSpan(
            text: '$label: ',
           style: const TextStyle(
            color: AppColors.deepBlue,
            fontWeight: FontWeight.w600,
           ),           
          ),
          TextSpan(text: value),
        ],
      ),
    );
  }

  Widget _detailRow(String label, double amount) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
               color: AppColors.deepBlue,
               fontWeight: FontWeight.w600,
              ),
              ),
            ),
          
          Text(_money(amount)),
        ],
      ),
    );
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final list = filteredInvoices;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
  title: const Text(
    'Invoices',
    style: TextStyle(
      fontWeight: FontWeight.bold,
      color: AppColors.deepBlue,
    ),
  ),
  backgroundColor: AppColors.background,
  foregroundColor: AppColors.deepBlue,
  elevation: 0,
  scrolledUnderElevation: 0,
  actions: [
    IconButton(
      tooltip: 'Invoice Settings',
      icon: const Icon(Icons.settings_outlined),
      onPressed: () {
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => const InvoiceSettingsScreen(),
          ),
        );
      },
    ),
    IconButton(
      tooltip: 'Refresh',
      onPressed: _loadData,
      icon: const Icon(
        Icons.refresh,
        color: AppColors.deepBlue,
      ),
    ),
    const SizedBox(width: 8),
  ],
),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: isLoading ? null : () => _openForm(),
        backgroundColor: AppColors.primaryBlue,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('New Invoice'),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  TextField(
                    controller: searchController,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Search Invoice / SO / Customer',
                      prefixIcon: const Icon(Icons.search),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: list.isEmpty
                        ? const Center(child: Text('No invoices found.'))
                        : ListView.builder(
                            itemCount: list.length,
                            itemBuilder: (context, index) {
                              final invoice = list[index];

                              return Card(
                                color: Colors.white,
                                margin: const EdgeInsets.only(bottom: 12),
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              invoice.invoiceNo,
                                              style: const TextStyle(
                                                fontSize: 17,
                                                fontWeight: FontWeight.bold,
                                                color: AppColors.primaryBlue,
                                              ),
                                            ),
                                          ),
                                          PopupMenuButton<String>(
                                            onSelected: (value) {
                                              if (value == 'view') {
                                                _showDetails(invoice);
                                              } else if (value == 'edit') {
                                                _openForm(existing: invoice);
                                              } else if (value == 'pdf') {
                                                _exportInvoice(
                                                  invoice,
                                                  asPdf: true,
                                                );
                                              } else if (value == 'word') {
                                                _exportInvoice(
                                                  invoice,
                                                  asPdf: false,
                                                );
                                              } else if (value == 'delete') {
                                                _deleteInvoice(invoice);
                                              } else if (value == 'delivery') {
                                                _toggleDelivery(invoice);
                                              }
                                            },
                                            itemBuilder: (_) => [
                                              if (invoice.status != 'Draft' &&
                                                  invoice.status != 'Cancelled')
                                                PopupMenuItem(
                                                  value: 'delivery',
                                                  child: Text(invoice.delivered
                                                      ? 'Undo Delivery'
                                                      : 'Mark Delivered'),
                                                ),
                                              const PopupMenuItem(
                                                value: 'view',
                                                child: Text('View'),
                                              ),
                                              PopupMenuItem(
                                                value: 'edit',
                                                child: Text('Edit'),
                                              ),
                                              PopupMenuItem(
                                                value: 'pdf',
                                                child: Row(
                                                  children: [
                                                    Icon(
                                                      Icons.picture_as_pdf,
                                                      color: Colors.red,
                                                    ),
                                                    SizedBox(width: 10),
                                                    Text('Download PDF'),
                                                  ],
                                                ),
                                              ),
                                              PopupMenuItem(
                                                value: 'word',
                                                child: Row(
                                                  children: [
                                                    Icon(
                                                      Icons.description,
                                                      color: Colors.blue,
                                                    ),
                                                    SizedBox(width: 10),
                                                    Text('Export Word'),
                                                  ],
                                                ),
                                              ),
                                              PopupMenuItem(
                                                value: 'delete',
                                                child: Text('Delete'),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                      Text(
                                        'Sales Order: ${invoice.salesOrderNo}',
                                      ),
                                      Text('Customer: ${invoice.customer}'),
                                      Text('Account: ${invoice.branch}'),
                                      if (invoice.delivered)
                                        const Text(
                                          'Delivered (stock reduced)',
                                          style: TextStyle(
                                            color: Colors.green,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              'Date: ${invoice.invoiceDate}',
                                            ),
                                          ),
                                          Text(
                                            _money(invoice.payableAmount),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              color: AppColors.brandGreen,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 5),
                                      Text(
                                        'Paid: ${_money(invoice.paymentAmount)}'
                                        '  |  Balance: ${_money(invoice.balanceAmount)}',
                                      ),
                                      Text('Status: ${invoice.status}'),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
    );
  }
}

// =====================================================
// FULL PAGE CREATE / EDIT INVOICE FORM
// =====================================================

class InvoiceFormPage extends StatefulWidget {
  final List<SalesOrder> salesOrders;
  final InvoiceRecord? existing;
  final String invoiceNumber;
  final AppUser currentUser;
  final String? lockedAccount;
  final Future<void> Function(
    InvoiceRecord invoice, {
    required bool asPdf,
    required bool showPrices,
  }) onExport;
  final Future<void> Function(InvoiceRecord invoice, {required bool showPrices})
      onPrint;

  const InvoiceFormPage({
    super.key,
    required this.currentUser,
    required this.lockedAccount,
    required this.onExport,
    required this.onPrint,
    required this.salesOrders,
    required this.existing,
    required this.invoiceNumber,
  });

  @override
  State<InvoiceFormPage> createState() => _InvoiceFormPageState();
}

class _InvoiceFormPageState extends State<InvoiceFormPage> {
  String? selectedOrderId;
  String status = 'Draft';

  late TextEditingController customerGstin;
  late TextEditingController billingAddress;
  late TextEditingController shippingAddress;
  late TextEditingController invoiceDate;
  late TextEditingController dueDate;
  late TextEditingController rentController;
  late TextEditingController advanceController;
  late TextEditingController paymentController;
  late TextEditingController paymentDateController;
  late TextEditingController paymentAccountController;
  late TextEditingController paymentNoteController;

  String paymentMethod = 'Bank Transfer';

  List<BankAccountOption> banks = [];
  String bankAccountId = '';
  bool _banksRequested = false;

  /// With Price / Without Price (affects PDF and print only).
  bool showPrices = true;

  /// Business account chosen for this invoice ('' = none yet, Overall view only).
  String accountFilter = '';

  List<SalesOrder> get orders => accountFilter.isEmpty
      ? widget.salesOrders
      : widget.salesOrders.where((o) => o.branch == accountFilter).toList();

  List<String> get accountNames => widget.currentUser.accounts
      .where((a) => !a.isOverall)
      .map((a) => a.name)
      .toList();

  List<InvoiceLine> items = [];

  final Map<int, TextEditingController> _discountControllers = {};
  final Map<int, TextEditingController> _gstControllers = {};

  SalesOrder? get selectedOrder {
    for (final order in orders) {
      if (salesOrderKey(order) == selectedOrderId) return order;
    }
    return null;
  }

  String today() => DateTime.now().toString().substring(0, 10);

  @override
  void initState() {
    super.initState();

    final old = widget.existing;
    accountFilter = old?.branch ?? widget.lockedAccount ?? "";

    selectedOrderId = findSalesOrderKey(orders, old?.salesOrderNo, old?.branch);

    customerGstin = TextEditingController(text: old?.customerGstin ?? '');
    billingAddress = TextEditingController(text: old?.billingAddress ?? '');
    shippingAddress = TextEditingController(text: old?.shippingAddress ?? '');
    invoiceDate = TextEditingController(text: old?.invoiceDate ?? today());
    dueDate = TextEditingController(text: old?.dueDate ?? '');
    rentController = TextEditingController(
      text: old?.additionalRent.toString() ?? '0',
    );
    advanceController = TextEditingController(
      text: old?.earlierAdvance.toString() ?? '0',
    );
    paymentController = TextEditingController(
      text: old?.paymentAmount.toString() ?? '0',
    );
    paymentDateController = TextEditingController(text: old?.paymentDate ?? '');
    paymentAccountController = TextEditingController(
      text: old?.paymentAccount ?? '',
    );
    paymentNoteController = TextEditingController(text: old?.paymentNote ?? '');

    accountFilter = old?.branch ?? widget.lockedAccount ?? '';

    if (old != null) {
      status = old.status;
      bankAccountId = old.bankAccountId;
      paymentMethod = old.paymentMethod.isEmpty
          ? 'Bank Transfer'
          : old.paymentMethod;

      items = old.items
          .map(
            (e) => InvoiceLine(
              product: e.product,
              hsnSac: e.hsnSac,
              quantity: e.quantity,
              rate: e.rate,
              discount: e.discount,
              gstRate: e.gstRate,
            ),
          )
          .toList();

      _syncItemControllers();
    } else if (orders.isNotEmpty) {
      final firstOrder = orders.first;
      selectedOrderId = salesOrderKey(firstOrder);

      items = firstOrder.items
          .map(
            (item) => InvoiceLine(
              product: item.product,
              hsnSac: item.hsn,
              quantity: item.quantity,
              rate: item.rate,
              gstRate: 18,
            ),
          )
          .toList();

      billingAddress.text = firstOrder.address;
      shippingAddress.text = firstOrder.address;

      _syncItemControllers();
      _applyInvoicePrices();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_banksRequested) return;
    _banksRequested = true;
    _loadBanks();
  }

  void _loadBanks() {
    LookupsService.bankAccounts().then((list) {
      if (!mounted) return;
      setState(() {
        banks = list;
        if (!list.any((b) => b.id == bankAccountId)) {
          bankAccountId = list.isNotEmpty ? list.first.id : '';
        }
      });
    }).catchError((_) {});
  }

  /// Product price in an INVOICE = the product's invoice price (it can be
  /// different from the quotation price). Not in the catalogue -> Sales Order rate.
  Future<void> _applyInvoicePrices() async {
    for (final item in items) {
      final found = await LookupsService.productByCode(item.product);
      if (found != null && found.invoicePrice > 0) {
        item.rate = found.invoicePrice;
        if (item.hsnSac.isEmpty) item.hsnSac = found.hsnCode;
      }
    }
    if (mounted) setState(() {});
  }

  void _syncItemControllers() {
    for (final controller in _discountControllers.values) {
      controller.dispose();
    }
    for (final controller in _gstControllers.values) {
      controller.dispose();
    }

    _discountControllers.clear();
    _gstControllers.clear();

    for (int i = 0; i < items.length; i++) {
      _discountControllers[i] = TextEditingController(
        text: items[i].discount.toString(),
      );
      _gstControllers[i] = TextEditingController(
        text: items[i].gstRate.toString(),
      );
    }
  }

  void _loadSalesOrder(SalesOrder order) {
    setState(() {
      selectedOrderId = salesOrderKey(order);

      billingAddress.text = order.address;
      shippingAddress.text = order.address;

      items = order.items
          .map(
            (item) => InvoiceLine(
              product: item.product,
              hsnSac: item.hsn,
              quantity: item.quantity,
              rate: item.rate,
              gstRate: 18,
            ),
          )
          .toList();

      _syncItemControllers();
    });
    _applyInvoicePrices();
  }

  double get subtotal => items.fold(0, (sum, item) => sum + item.taxableAmount);
  double get cgst => items.fold(0, (sum, item) => sum + item.cgst);
  double get sgst => items.fold(0, (sum, item) => sum + item.sgst);
  double get totalGst => cgst + sgst;
  double get rent => double.tryParse(rentController.text) ?? 0;
  double get advance => double.tryParse(advanceController.text) ?? 0;
  double get payment => double.tryParse(paymentController.text) ?? 0;
  double get lineRent => items.fold(0, (sum, item) => sum + item.rent);
  double get invoiceTotal => subtotal + totalGst + rent + lineRent;

  double get payable =>
      (invoiceTotal - advance).clamp(0, double.infinity).toDouble();

  double get balance =>
      (payable - payment).clamp(0, double.infinity).toDouble();

  String money(double value) => '₹${value.toStringAsFixed(2)}';

  InvoiceRecord? _buildInvoice() {
    final order = selectedOrder;

    if (order == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Select a Sales Order.')));
      return null;
    }

    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No products in this Sales Order.')),
      );
      return null;
    }

    if (advance < 0 || payment < 0 || rent < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Amount cannot be negative.')),
      );
      return null;
    }

    for (final it in items) {
      if (it.discount + it.advance > it.grossAmount + 0.005) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Discount + Advance is more than the amount of ${it.product}.'),
          ),
        );
        return null;
      }
    }

    if (payment > payable + 0.005) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Payment received is more than the payable amount.'),
        ),
      );
      return null;
    }

    if (status == 'Partially Paid' &&
        (payment <= 0 || payment >= payable - 0.005)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Partially Paid: enter an Amount Paid that is more than 0 and less than the payable amount.',
          ),
        ),
      );
      return null;
    }

    if (payment > 0 && (status == 'Draft' || status == 'Cancelled')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Set the Invoice Status to Confirmed / Partially Paid / Paid (not Draft / Cancelled) to record a payment.',
          ),
        ),
      );
      return null;
    }

    int? accountId = order.accountId;
    for (final a in widget.currentUser.accounts) {
      if (accountId == null && a.name == order.branch) accountId = a.id;
    }
    String bankLabel = '';
    for (final b in banks) {
      if (b.id == bankAccountId) bankLabel = b.label;
    }

    final invoice = InvoiceRecord(
      invoiceNo: widget.invoiceNumber,
      salesOrderNo: order.orderId,
      customer: order.customer,
      branch: order.branch,
      customerGstin: customerGstin.text.trim(),
      billingAddress: billingAddress.text.trim(),
      shippingAddress: shippingAddress.text.trim(),
      invoiceDate: invoiceDate.text.trim(),
      dueDate: dueDate.text.trim(),
      status: status,
      additionalRent: rent,
      earlierAdvance: advance,
      paymentAmount: payment,
      paymentDate: paymentDateController.text.trim(),
      paymentMethod: paymentMethod,
      paymentAccount: bankLabel,
      paymentNote: paymentNoteController.text.trim(),
      items: items,
    )
      ..accountId = accountId
      ..bankAccountId = bankAccountId;

    return invoice;
  }

  void _save() {
    final invoice = _buildInvoice();
    if (invoice == null) return;
    Navigator.pop(context, invoice);
  }

  /// PDF / Print: ask first whether the invoice should be saved.
  Future<void> _output({required bool asPdf, required bool print}) async {
    final invoice = _buildInvoice();
    if (invoice == null) return;
    final choice = await askSaveBeforeOutput(context, 'invoice');
    if (choice == null || !mounted) return;
    if (choice == 'save') {
      invoice.afterSave = print ? 'print' : 'pdf';
      invoice.afterSaveShowPrices = showPrices;
      Navigator.pop(context, invoice);
      return;
    }
    if (print) {
      await widget.onPrint(invoice, showPrices: showPrices);
    } else {
      await widget.onExport(invoice, asPdf: asPdf, showPrices: showPrices);
    }
  }

  Future<void> _exportCurrent({required bool asPdf}) =>
      _output(asPdf: asPdf, print: false);

  Future<void> _printCurrent() => _output(asPdf: true, print: true);

  @override
  void dispose() {
    customerGstin.dispose();
    billingAddress.dispose();
    shippingAddress.dispose();
    invoiceDate.dispose();
    dueDate.dispose();
    rentController.dispose();
    advanceController.dispose();
    paymentController.dispose();
    paymentDateController.dispose();
    paymentAccountController.dispose();
    paymentNoteController.dispose();

    for (final controller in _discountControllers.values) {
      controller.dispose();
    }
    for (final controller in _gstControllers.values) {
      controller.dispose();
    }

    super.dispose();
  }

  Widget _textField(
    TextEditingController controller,
    String label, {
    bool number = false,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: number
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
        ),
        onChanged: (_) => setState(() {}),
      ),
    );
  }

  Widget _sectionCard({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    return Card(
      color: Colors.white,
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: AppColors.primaryBlue),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primaryBlue,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    );
  }

  Widget _totalRow(String label, double amount, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
          Text(
            money(amount),
            style: TextStyle(
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              color: bold ? AppColors.primaryBlue : null,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final validOrderIds = orders.map(salesOrderKey).toSet();

    final safeSelectedOrderId = validOrderIds.contains(selectedOrderId)
        ? selectedOrderId
        : null;

    final order = selectedOrder;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primaryBlue,
        foregroundColor: AppColors.textPrimary,
        title: Text(
          widget.existing == null ? 'Create Tax Invoice' : 'Edit Tax Invoice',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 850),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'INVOICE NUMBER',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            widget.invoiceNumber,
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primaryBlue,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  _sectionCard(
                    title: 'Sales Order Details',
                    icon: Icons.receipt_long,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AccountPicker(
                          accounts: accountNames,
                          value: accountFilter,
                          locked: widget.lockedAccount != null,
                          onChanged: (v) => setState(() {
                            accountFilter = v;
                            selectedOrderId = null;
                            items = [];
                          }),
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          key: ValueKey('so_$accountFilter'),
                          initialValue: safeSelectedOrderId,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: 'Select Sales Order Number',
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          items: orders.map((so) {
                            return DropdownMenuItem<String>(
                              value: salesOrderKey(so),
                              child: Text(
                                '${so.orderId} - ${so.customer}${accountFilter.isEmpty ? ' (${so.branch})' : ''}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }).toList(),
                          onChanged: (value) {
                            if (value == null) return;

                            final selected = orders.firstWhere(
                              (so) => salesOrderKey(so) == value,
                            );

                            _loadSalesOrder(selected);
                          },
                        ),
                        if (order != null) ...[
                          const SizedBox(height: 14),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.background,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Customer: ${order.customer}'),
                                Text('Branch: ${order.branch}'),
                                Text('Sales Order: ${order.orderId}'),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  _sectionCard(
                    title: 'Invoice Type',
                    icon: Icons.price_change_outlined,
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        showPrices ? 'With Price' : 'Without Price',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        'Turn off to hide rate and amount in the PDF / print.',
                      ),
                      value: showPrices,
                      onChanged: (value) => setState(() => showPrices = value),
                    ),
                  ),
                  _sectionCard(
                    title: 'From Address',
                    icon: Icons.image_outlined,
                    child: DocumentBrandingCard(),
                  ),
                  _sectionCard(
                    title: 'Customer & Address Details',
                    icon: Icons.person_outline,
                    child: Column(
                      children: [
                        _textField(customerGstin, 'Customer GSTIN'),
                        _textField(
                          billingAddress,
                          'Billing Address',
                          maxLines: 3,
                        ),
                        _textField(
                          shippingAddress,
                          'Shipping Address',
                          maxLines: 3,
                        ),
                        _textField(invoiceDate, 'Invoice Date (YYYY-MM-DD)'),
                        _textField(dueDate, 'Due Date (YYYY-MM-DD)'),
                      ],
                    ),
                  ),

                  _sectionCard(
                    title: 'Product Details & GST',
                    icon: Icons.inventory_2_outlined,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (items.isEmpty)
                          const Text('Select a Sales Order to load products.'),
                        ...items.asMap().entries.map((entry) {
                          final index = entry.key;
                          final item = entry.value;

                          return Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.background,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.product,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: AppColors.primaryBlue,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text('HSN/SAC: ${item.hsnSac}'),
                                Text('Quantity: ${item.quantity}'),
                                Text('Rate: ${money(item.rate)}'),
                                const SizedBox(height: 10),
                                TextField(
                                  controller: _discountControllers[index],
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: const InputDecoration(
                                    labelText: 'Discount Amount (₹)',
                                    filled: true,
                                    fillColor: Colors.white,
                                    border: OutlineInputBorder(),
                                  ),
                                  onChanged: (value) {
                                    item.discount = double.tryParse(value) ?? 0;
                                    setState(() {});
                                  },
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextFormField(
                                        key: ValueKey('adv_${selectedOrderId}_$index'),
                                        initialValue: item.advance == 0
                                            ? ''
                                            : item.advance.toString(),
                                        keyboardType:
                                            const TextInputType.numberWithOptions(
                                              decimal: true,
                                            ),
                                        decoration: const InputDecoration(
                                          labelText: 'Advance (-) ₹',
                                          filled: true,
                                          fillColor: Colors.white,
                                          border: OutlineInputBorder(),
                                        ),
                                        onChanged: (value) {
                                          item.advance =
                                              double.tryParse(value) ?? 0;
                                          setState(() {});
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: TextFormField(
                                        key: ValueKey('rent_${selectedOrderId}_$index'),
                                        initialValue: item.rent == 0
                                            ? ''
                                            : item.rent.toString(),
                                        keyboardType:
                                            const TextInputType.numberWithOptions(
                                              decimal: true,
                                            ),
                                        decoration: const InputDecoration(
                                          labelText: 'Rent (+) ₹',
                                          filled: true,
                                          fillColor: Colors.white,
                                          border: OutlineInputBorder(),
                                        ),
                                        onChanged: (value) {
                                          item.rent =
                                              double.tryParse(value) ?? 0;
                                          setState(() {});
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                TextFormField(
                                  key: ValueKey('color_${selectedOrderId}_$index'),
                                  initialValue: item.color,
                                  decoration: const InputDecoration(
                                    labelText: 'Color',
                                    filled: true,
                                    fillColor: Colors.white,
                                    border: OutlineInputBorder(),
                                  ),
                                  onChanged: (value) => item.color = value,
                                ),
                                const SizedBox(height: 10),
                                TextFormField(
                                  key: ValueKey('empty_${selectedOrderId}_$index'),
                                  initialValue: item.empty,
                                  decoration: const InputDecoration(
                                    labelText: ' ',
                                    filled: true,
                                    fillColor: Colors.white,
                                    border: OutlineInputBorder(),
                                  ),
                                  onChanged: (value) => item.empty = value,
                                ),
                                const SizedBox(height: 10),
                                TextField(
                                  controller: _gstControllers[index],
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: const InputDecoration(
                                    labelText: 'GST Rate (%)',
                                    filled: true,
                                    fillColor: Colors.white,
                                    border: OutlineInputBorder(),
                                  ),
                                  onChanged: (value) {
                                    item.gstRate = double.tryParse(value) ?? 0;
                                    setState(() {});
                                  },
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  children: [
                                    for (final preset in const [5.0, 12.0, 18.0, 28.0])
                                      ChoiceChip(
                                        label: Text('${preset.toStringAsFixed(0)}%'),
                                        selected: item.gstRate == preset,
                                        onSelected: (_) {
                                          item.gstRate = preset;
                                          _gstControllers[index]?.text =
                                              preset.toString();
                                          setState(() {});
                                        },
                                      ),
                                    const Padding(
                                      padding: EdgeInsets.only(top: 8),
                                      child: Text('or type any rate above'),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                _totalRow('Taxable Amount', item.taxableAmount),
                                _totalRow('CGST', item.cgst),
                                _totalRow('SGST', item.sgst),
                                const Divider(),
                                if (item.rent > 0) _totalRow('Rent (+)', item.rent),
                                _totalRow('Item Total', item.totalWithRent, bold: true),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),

                  _sectionCard(
                    title: 'Payment Details',
                    icon: Icons.payments_outlined,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _textField(
                          paymentController,
                          'Payment Received Amount (₹)',
                          number: true,
                        ),
                        _textField(
                          paymentDateController,
                          'Payment Date (YYYY-MM-DD)',
                        ),
                        DropdownButtonFormField<String>(
                          initialValue: paymentMethod,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: 'Payment Method',
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          items:
                              const [
                                'Cash',
                                'Bank Transfer',
                                'UPI',
                                'Cheque',
                                'Card',
                              ].map((value) {
                                return DropdownMenuItem<String>(
                                  value: value,
                                  child: Text(
                                    value,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }).toList(),
                          onChanged: (value) {
                            if (value != null) {
                              setState(() => paymentMethod = value);
                            }
                          },
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          key: ValueKey('bank_${banks.length}_$bankAccountId'),
                          initialValue: banks.any((b) => b.id == bankAccountId)
                              ? bankAccountId
                              : null,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: 'Bank Account',
                            hintText: banks.isEmpty
                                ? 'No bank accounts found (run DB migration 009)'
                                : 'Select bank account',
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          items: banks
                              .map(
                                (b) => DropdownMenuItem(
                                  value: b.id,
                                  child: Text(
                                    b.label,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) =>
                              setState(() => bankAccountId = v ?? ''),
                        ),
                        if (widget.currentUser.isOwner)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: () async {
                                if (await showBankAccountsDialog(context)) {
                                  _loadBanks();
                                }
                              },
                              icon: const Icon(Icons.account_balance, size: 18),
                              label: const Text('Manage bank accounts'),
                            ),
                          ),
                        if (banks.any((b) => b.id == bankAccountId))
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              () {
                                final b = banks.firstWhere(
                                  (x) => x.id == bankAccountId,
                                );
                                return 'Customer pays to: ${b.accountHolderName} | A/c ${b.accountNumber} | IFSC ${b.ifscCode} | ${b.branchName} (${b.accountType})';
                              }(),
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          ),
                        const SizedBox(height: 12),
                        _textField(
                          paymentNoteController,
                          'Payment Note',
                          maxLines: 2,
                        ),
                      ],
                    ),
                  ),

                  _sectionCard(
                    title: 'Invoice Summary',
                    icon: Icons.summarize_outlined,
                    child: Column(
                      children: [
                        _totalRow('Subtotal', subtotal),
                        _totalRow('CGST', cgst),
                        _totalRow('SGST', sgst),
                        _totalRow('Total GST', totalGst),
                        if (lineRent > 0) _totalRow('Product Rent', lineRent),
                        if (rent > 0) _totalRow('Rent', rent),
                        const Divider(),
                        _totalRow('Invoice Total', invoiceTotal),
                        if (advance > 0) _totalRow('Earlier Advance (-)', advance),
                        _totalRow('Payable Amount', payable, bold: true),
                        _totalRow('Payment Received (-)', payment),
                        const Divider(),
                        _totalRow('Balance Amount', balance, bold: true),
                      ],
                    ),
                  ),

                  _sectionCard(
                    title: 'Invoice Status',
                    icon: Icons.flag_outlined,
                    child: DropdownButtonFormField<String>(
                      initialValue: status,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Invoice Status',
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      items:
                          const [
                            'Draft',
                            'Confirmed',
                            'Partially Paid',
                            'Paid',
                            'Cancelled',
                          ].map((value) {
                            return DropdownMenuItem<String>(
                              value: value,
                              child: Text(
                                value,
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setState(() {
                            status = value;
                            // Paid -> the full payable amount is received.
                            if (value == 'Paid') {
                              paymentController.text =
                                  payable.toStringAsFixed(2);
                            }
                          });
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 12,
                offset: const Offset(0, -3),
              ),
            ],
          ),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  SizedBox(
                    width: 110,
                    child: OutlinedButton.icon(
                      onPressed: () => _exportCurrent(asPdf: true),
                      icon: Icon(Icons.picture_as_pdf_outlined, size: 18),
                      label: Text('PDF'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryBlue, side: const BorderSide(color: AppColors.primaryBlue),
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        minimumSize: const Size(0, 34),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 130,
                    child: (showPrices)
                        ? FilledButton.icon(
                            onPressed: () => setState(() => showPrices = true),
                            icon: Icon(Icons.currency_rupee, size: 18),
                            label: Text('With Price'),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primaryBlue,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(0, 34),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          )
                        : OutlinedButton.icon(
                            onPressed: () => setState(() => showPrices = true),
                            icon: Icon(Icons.currency_rupee, size: 18),
                            label: Text('With Price'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primaryBlue,
                              side: const BorderSide(color: AppColors.primaryBlue),
                              minimumSize: const Size(0, 34),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                  ),
                  SizedBox(
                    width: 150,
                    child: (!showPrices)
                        ? FilledButton.icon(
                            onPressed: () => setState(() => showPrices = false),
                            icon: Icon(Icons.visibility_off_outlined, size: 18),
                            label: Text('Without Price'),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primaryBlue,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(0, 34),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          )
                        : OutlinedButton.icon(
                            onPressed: () => setState(() => showPrices = false),
                            icon: Icon(Icons.visibility_off_outlined, size: 18),
                            label: Text('Without Price'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primaryBlue,
                              side: const BorderSide(color: AppColors.primaryBlue),
                              minimumSize: const Size(0, 34),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                  ),
                  SizedBox(
                    width: 110,
                    child: OutlinedButton.icon(
                      onPressed: _printCurrent,
                      icon: Icon(Icons.print_outlined, size: 18),
                      label: Text('Print'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryBlue, side: const BorderSide(color: AppColors.primaryBlue),
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        minimumSize: const Size(0, 34),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 140,
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryBlue,
                        side: const BorderSide(color: AppColors.primaryBlue),
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        minimumSize: const Size(0, 34),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('Cancel'),
                    ),
                  ),
                  SizedBox(
                    width: 160,
                    child: FilledButton.icon(
                      onPressed: _save,
                      icon: const Icon(Icons.save_outlined),
                      label: const Text('Save Invoice'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primaryBlue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        minimumSize: const Size(0, 34),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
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
}
