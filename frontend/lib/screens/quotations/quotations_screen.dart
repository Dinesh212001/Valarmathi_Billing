import 'dart:typed_data';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../core/theme/app_colors.dart';
import '../../core/network/api_client.dart';
import '../../models/auth/app_user.dart';
import '../../services/lookups_service.dart';
import '../../widgets/account_picker.dart';
import '../../widgets/bank_accounts_dialog.dart';
import '../../widgets/save_before_output_dialog.dart';
import '../../core/document_branding.dart';
import '../../services/quotations_service.dart';
import '../../services/sales_orders_service.dart';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:file_picker/file_picker.dart';
import 'package:docx_dart/docx_dart.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';

import '../sales_orders/sales_orders_screen.dart';
import 'quotation_settings_screen.dart';

// =====================================================
// PREMIUM TEAL COLORS
// =====================================================

const Color _teal = AppColors.primaryBlue;
const Color _tealGreen = AppColors.blue;
const Color _green = AppColors.brandGreen;
const Color _blue = AppColors.blue;
const Color _background = AppColors.background;
const Color _lightTeal = AppColors.lightBlueBackground;
const Color _darkText = AppColors.textPrimary;
const Color _greyText = AppColors.textSecondary;
const Color _border = AppColors.border;

// =====================================================
// QUOTATION MODEL
// =====================================================

class QuotationLine {
  String product;
  String hsnSac;
  int quantity;
  double rate;
  double advance;
  double discount;
  String discountInput;
  double rent;
  String empty;
  String colourName;

  QuotationLine({
    required this.product,
    required this.hsnSac,
    required this.quantity,
    required this.rate,
    this.advance = 0,
    this.discount = 0,
    this.discountInput = '',
    this.rent = 0,
    this.empty = '',
    this.colourName = '',
  });

  double get grossAmount => quantity * rate;

  double calculateDiscount(String input) {
    final value = input.trim();

    if (value.isEmpty) return 0;

    if (value.endsWith('%')) {
      final percentage =
          double.tryParse(value.substring(0, value.length - 1).trim()) ?? 0;
      return grossAmount * percentage / 100;
    }

    return double.tryParse(value) ?? 0;
  }

  double get total => grossAmount - advance - discount + rent;

  Map<String, dynamic> toJson() => {
    'product': product,
    'hsnSac': hsnSac,
    'quantity': quantity,
    'rate': rate,
    'advance': advance,
    'discount': discount,
    'discountInput': discountInput,
    'rent': rent,
    'empty': empty,
    'colourName': colourName,
  };

  factory QuotationLine.fromJson(Map<String, dynamic> json) {
    final oldDiscount = (json['discount'] as num?)?.toDouble() ?? 0;

    return QuotationLine(
      product: json['product']?.toString() ?? '',
      hsnSac: json['hsnSac']?.toString() ?? '',
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      rate: (json['rate'] as num?)?.toDouble() ?? 0,
      advance: (json['advance'] as num?)?.toDouble() ?? 0,
      discount: oldDiscount,
      discountInput:
          json['discountInput']?.toString() ?? oldDiscount.toString(),
      rent: (json['rent'] as num?)?.toDouble() ?? 0,
      empty: json['empty']?.toString() ?? '',
      colourName: json['colourName']?.toString() ?? '',
    );
  }
}

class Quotation {
  /// Backend id (null until the quotation is saved on the server).
  int? id;
  /// Set when the user chose "Save & continue" on a PDF / Print: 'pdf' or 'print'.
  String? afterSave;
  String quotationId;
  String salesOrderNo;
  String customer;
  String branch;
  String address;
  String date;
  String validUntil;
  String status;
  bool showPrices;
  bool includeGst;
  double gstRate;
  double additionalRent;
  List<QuotationLine> items;
  String createdByUserId = '';
  String createdByName = '';

  /// Business account chosen for a NEW quotation (taken from its Sales Order).
  int? accountId;

  /// Bank account (UUID) printed / used for this quotation.
  String bankAccountId = '';

  /// Total advance / amount received against this quotation. Saving a higher
  /// value adds a receipt to the Payments page.
  double amountPaid = 0;
  String paymentMethod = 'Cash';

  Quotation({
    required this.quotationId,
    required this.salesOrderNo,
    required this.customer,
    required this.branch,
    required this.address,
    required this.date,
    required this.validUntil,
    required this.status,
    required this.showPrices,
    required this.includeGst,
    required this.gstRate,
    required this.additionalRent,
    required this.items,
    this.createdByUserId = '',
    this.createdByName = '',
  });

  double get subtotal => items.fold(0, (sum, item) => sum + item.total);

  double get gst => includeGst ? subtotal * gstRate / 100 : 0;

  double get total => subtotal + gst + additionalRent;

  Map<String, dynamic> toJson() => {
    'quotationId': quotationId,
    'salesOrderNo': salesOrderNo,
    'customer': customer,
    'branch': branch,
    'address': address,
    'date': date,
    'validUntil': validUntil,
    'status': status,
    'showPrices': showPrices,
    'includeGst': includeGst,
    'gstRate': gstRate,
    'additionalRent': additionalRent,
    'items': items.map((e) => e.toJson()).toList(),
    'createdByUserId': createdByUserId,
    'createdByName': createdByName,
  };

  factory Quotation.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];

    return Quotation(
      quotationId: json['quotationId']?.toString() ?? '',
      salesOrderNo: json['salesOrderNo']?.toString() ?? '',
      customer: json['customer']?.toString() ?? '',
      branch: json['branch']?.toString() ?? '',
      address: json['address']?.toString() ?? '',
      date: json['date']?.toString() ?? '',
      validUntil: json['validUntil']?.toString() ?? '',
      status: json['status']?.toString() ?? 'Draft',
      showPrices: json['showPrices'] as bool? ?? true,
      includeGst: json['includeGst'] as bool? ?? false,
      gstRate: (json['gstRate'] as num?)?.toDouble() ?? 0,
      additionalRent: (json['additionalRent'] as num?)?.toDouble() ?? 0,
      createdByUserId: json['createdByUserId']?.toString() ?? '',
      createdByName: json['createdByName']?.toString() ?? '',
      items: rawItems is List
          ? rawItems
                .whereType<Map>()
                .map(
                  (e) => QuotationLine.fromJson(Map<String, dynamic>.from(e)),
                )
                .toList()
          : [],
    );
  }
}

// =====================================================
// QUOTATIONS SCREEN
// =====================================================

class QuotationsScreen extends StatefulWidget {
  final AppUser currentUser;

  /// Account name when one account is selected at the top; null = Overall view.
  final String? lockedAccount;

  const QuotationsScreen({
    super.key,
    required this.currentUser,
    this.lockedAccount,
  });

  @override
  State<QuotationsScreen> createState() => _QuotationsScreenState();
}

class _QuotationsScreenState extends State<QuotationsScreen> {
  final TextEditingController searchController = TextEditingController();

  List<SalesOrder> salesOrders = [];
  List<Quotation> quotations = [];

  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  void _toast(String message, {bool ok = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: ok ? _green : Colors.red,
      ),
    );
  }

  String _errorText(Object e, String fallback) =>
      e is ApiException ? e.message : fallback;

  /// Loads Sales Orders and Quotations of the selected account from the backend.
  Future<void> _loadData() async {
    if (mounted) setState(() => isLoading = true);

    try {
      final orders = await SalesOrdersService.fetchAll();
      salesOrders = orders.where((order) => order.orderId.isNotEmpty).toList();
      quotations = await QuotationsService.fetchAll(salesOrders);
    } catch (e) {
      debugPrint('Quotation loading error: $e');
      _toast(_errorText(e, 'Unable to load Quotations.'));
    }

    if (mounted) setState(() => isLoading = false);
  }

  String _money(double value) => '\u20B9${value.toStringAsFixed(2)}';

  List<Quotation> get filteredQuotations {
    final search = searchController.text.trim().toLowerCase();

    return quotations.where((q) {
      return q.quotationId.toLowerCase().contains(search) ||
          q.salesOrderNo.toLowerCase().contains(search) ||
          q.customer.toLowerCase().contains(search) ||
          q.status.toLowerCase().contains(search);
    }).toList()..sort((a, b) => b.quotationId.compareTo(a.quotationId));
  }

  Future<void> _openForm({Quotation? existing}) async {
    await _loadData();

    if (!mounted) return;

    if (salesOrders.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No Sales Orders found. First create and save a Sales Order.',
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final result = await Navigator.push<Quotation>(
      context,
      MaterialPageRoute(
        builder: (_) => QuotationFormPage(
          salesOrders: List<SalesOrder>.from(salesOrders),
          currentUser: widget.currentUser,
          lockedAccount: widget.lockedAccount,
          existing: existing,
          quotationNumber: existing?.quotationId ?? 'Auto',
          onExport: (quotation, {required asPdf}) =>
              _exportQuotation(quotation, asPdf: asPdf),
          onPrint: (quotation) =>
              _exportQuotation(quotation, asPdf: true, print: true),
        ),
      ),
    );

    if (result == null || !mounted) return;

    result.id = existing?.id;

    try {
      final saved = await QuotationsService.save(
        result,
        salesOrders,
      );
      await _loadData();
      _toast('Quotation ${saved.quotationId} saved successfully!', ok: true);
      if (result.afterSave != null) {
        saved.showPrices = result.showPrices;
        await _exportQuotation(
          saved,
          asPdf: true,
          print: result.afterSave == 'print',
        );
      }
    } catch (e) {
      debugPrint('Quotation save error: $e');
      _toast(_errorText(e, 'Quotation save failed.'));
    }
  }

  Future<void> _deleteQuotation(Quotation quotation) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Quotation?'),
        content: Text('Delete ${quotation.quotationId} permanently?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await QuotationsService.delete(quotation);
      await _loadData();
      _toast('Quotation deleted.', ok: true);
    } catch (e) {
      debugPrint('Quotation delete error: $e');
      _toast(_errorText(e, 'Quotation delete failed.'));
    }
  }

  // =====================================================
  // PDF AND WORD EXPORT
  // =====================================================

  String _lastQuotationPageSize = 'A4';

  Future<String?> _chooseQuotationPageSize() async {
    final selected = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Choose quotation page size'),
        content: const Text(
          'Select the paper size for your quotation export.',
        ),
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
    if (selected != null) _lastQuotationPageSize = selected;
    return selected;
  }

  Future<void> _exportQuotation(
    Quotation q, {
    required bool asPdf,
    bool print = false,
  }) async {
    try {
      Uint8List bytes;

      if (asPdf) {
        final pageSize = await _chooseQuotationPageSize();
        if (pageSize == null || !mounted) return;
        final isA3 = pageSize == 'A3';

        // Use the independently selected header images from Quotation Settings.
        // GSTIN / address / mobile of the SELECTED account (Settings > Business Accounts).
        final accountProfile =
            await LookupsService.accountProfileByName(q.branch.trim());
        final companyBlock = (accountProfile ??
                AccountProfile(id: 0, code: '', name: q.branch.trim()))
            .headerText(
          defaultAddress:
              '44C-3, NORTH EXTENSION, AMMAPET, SALEM\n-636003 TAMILNADU INDIA',
          defaultMobile: 'Mobile: 9843076288, 8072697398',
          defaultGstin: '33JIYPS4565R1ZP',
        );

        final prefs = await SharedPreferences.getInstance();
        final muruganBase64 = prefs.getString(
          QuotationSettingsScreen.muruganImageKey,
        );
        final logoBase64 = prefs.getString(
          QuotationSettingsScreen.companyLogoKey,
        );

        final Uint8List? muruganBytes =
            muruganBase64 == null || muruganBase64.isEmpty
                ? null
                : Uint8List.fromList(base64Decode(muruganBase64));
        final Uint8List? logoBytes =
            logoBase64 == null || logoBase64.isEmpty
                ? null
                : Uint8List.fromList(base64Decode(logoBase64));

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
        final pdfDocument = pw.Document(theme: pdfTheme);
        // Use standard portrait paper sizes. Do not force landscape;
        // the selected A4 or A3 size is passed directly to the PDF page.
        final pageFormat = isA3 ? PdfPageFormat.a3 : PdfPageFormat.a4;
        final pageMargin = isA3 ? 28.0 : 22.0;
        final outerPadding = isA3 ? 9.0 : 7.0;
        final contentWidth =
            pageFormat.width - (pageMargin * 2) - (outerPadding * 2);
        final imageWidth = isA3 ? 132.0 : 110.0;
        final companyTextWidth = contentWidth - (imageWidth * 2);

        // Match the readable Calibri typography used on the invoice.
        final smallFont = isA3 ? 12.0 : 10.0;
        final labelFont = isA3 ? 12.0 : 10.0;
        final cellPadding = isA3 ? 6.0 : 5.0;

        pw.Widget borderedCell(
          String label,
          String value, {
          bool boldLabel = true,
          double fontSize = 7.2,
          double height = 25,
        }) => pw.Container(
          height: height,
          padding: pw.EdgeInsets.all(cellPadding),
          alignment: pw.Alignment.centerLeft,
          decoration: pw.BoxDecoration(
            border: pw.Border.all(width: 0.55, color: PdfColors.black),
          ),
          child: pw.RichText(
            text: pw.TextSpan(
              children: [
                pw.TextSpan(
                  text: '$label  ',
                  style: pw.TextStyle(
                    fontSize: fontSize,
                    fontWeight: boldLabel ? pw.FontWeight.bold : pw.FontWeight.normal,
                  ),
                ),
                pw.TextSpan(
                  text: value,
                  style: pw.TextStyle(fontSize: fontSize),
                ),
              ],
            ),
          ),
        );

        pw.Widget blankField(String label, {double height = 25}) =>
            borderedCell(label, '', height: height, fontSize: labelFont);


        // Separate heading and entry boxes, matching the reference:
        // heading row, value row, second heading row, second value row.
        pw.Widget referenceLabelCell(String label) => pw.Container(
              height: isA3 ? 30 : 25,
              padding: pw.EdgeInsets.symmetric(
                horizontal: cellPadding,
                vertical: cellPadding,
              ),
              alignment: pw.Alignment.centerLeft,
              decoration: pw.BoxDecoration(
                border: pw.Border.all(width: 0.55, color: PdfColors.black),
              ),
              child: pw.Text(
                label,
                maxLines: 2,
                style: pw.TextStyle(
                  fontSize: labelFont,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            );

        pw.Widget referenceValueCell(String value) => pw.Container(
              height: isA3 ? 30 : 25,
              padding: pw.EdgeInsets.symmetric(
                horizontal: cellPadding,
                vertical: cellPadding,
              ),
              alignment: pw.Alignment.centerLeft,
              decoration: pw.BoxDecoration(
                border: pw.Border.all(width: 0.55, color: PdfColors.black),
              ),
              child: pw.Text(
                value,
                maxLines: 2,
                style: pw.TextStyle(fontSize: smallFont),
              ),
            );

        // Build the product table according to the selected quotation type.
        // With Price: show rate, discount and total columns.
        // Without Price: show only product-identification and quantity columns.
        final productHeadings = q.showPrices
            ? ['S.No', 'HSN / SAC', 'Item Description', 'Qty', 'Rate / Item', 'Disc%', 'Total']
            : ['S.No', 'HSN / SAC', 'Item Description', 'Qty', 'Discount', 'Colour'];

        final productRows = <pw.TableRow>[
          pw.TableRow(
            decoration: const pw.BoxDecoration(
              color: PdfColor.fromInt(0xFFE9EDF0),
            ),
            children: [
              for (final heading in productHeadings)
                pw.Container(
                  padding: pw.EdgeInsets.all(cellPadding),
                  alignment: pw.Alignment.center,
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(width: 0.55),
                  ),
                  child: pw.Text(
                    heading,
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(
                      fontSize: smallFont,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
        ];

        for (var i = 0; i < q.items.length; i++) {
          final item = q.items[i];
          final values = q.showPrices
              ? [
                  '${i + 1}',
                  item.hsnSac,
                  item.product,
                  '${item.quantity.toStringAsFixed(2)} Pc(s)',
                  item.rate.toStringAsFixed(2),
                  (item.grossAmount <= 0
                          ? 0.0
                          : item.discount / item.grossAmount * 100)
                      .toStringAsFixed(2),
                  item.total.toStringAsFixed(2),
                ]
              : [
                  '${i + 1}',
                  item.hsnSac,
                  item.product,
                  '${item.quantity.toStringAsFixed(2)} Pc(s)',
                  item.discountInput.trim().isEmpty || item.grossAmount <= 0
                      ? ''
                      : '${(item.discount / item.grossAmount * 100).toStringAsFixed(2)}%',
                  item.colourName.trim(),
                ];

          productRows.add(
            pw.TableRow(
              children: [
                for (var c = 0; c < values.length; c++)
                  pw.Container(
                    constraints: pw.BoxConstraints(
                      minHeight: isA3 ? 30 : 25,
                    ),
                    padding: pw.EdgeInsets.all(cellPadding),
                    alignment: c == 2
                        ? pw.Alignment.centerLeft
                        : pw.Alignment.center,
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(width: 0.55),
                    ),
                    child: pw.Text(
                      values[c],
                      textAlign: c == 2
                          ? pw.TextAlign.left
                          : pw.TextAlign.center,
                      style: pw.TextStyle(fontSize: smallFont),
                    ),
                  ),
              ],
            ),
          );
        }

        // Print only the actual quotation items; do not add empty product rows.

        pdfDocument.addPage(
          pw.Page(
            pageFormat: pageFormat,
            margin: pw.EdgeInsets.all(pageMargin),
            theme: pdfTheme,
            build: (context) => pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Center(
                  child: pw.Text(
                    'QUOTATION',
                    style: pw.TextStyle(
                      fontSize: isA3 ? 16 : 13,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
                pw.SizedBox(height: 5),
                pw.Container(
                  decoration: pw.BoxDecoration(
                      border: pw.Border.all(width: 0.9),
                    ),
                    padding: pw.EdgeInsets.all(isA3 ? 9 : 7),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                      children: [
                    pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.center,
                      children: [
                        pw.SizedBox(
                          width: isA3 ? 132 : 110,
                          height: isA3 ? 132 : 110,
                          child: pw.Center(
                            child: muruganBytes == null
                                ? pw.SizedBox()
                                : pw.Image(
                                    pw.MemoryImage(muruganBytes),
                                    width: isA3 ? 132 : 110,
                                    height: isA3 ? 132 : 110,
                                    fit: pw.BoxFit.contain,
                                  ),
                          ),
                        ),
                        pw.SizedBox(
                          width: companyTextWidth,
                          child: pw.Column(
                            mainAxisSize: pw.MainAxisSize.min,
                            children: [
                              pw.Text(
                                q.branch.trim().isNotEmpty
                                    ? q.branch.trim().toUpperCase()
                                    : 'VALARMATHI INDUSTRIES',
                                textAlign: pw.TextAlign.center,
                                maxLines: 2,
                                style: pw.TextStyle(
                                  fontSize: isA3 ? 22 : 18,
                                  fontWeight: pw.FontWeight.bold,
                                ),
                              ),
                              pw.SizedBox(height: 3),
                              pw.Text(
                                companyBlock,
                                textAlign: pw.TextAlign.center,
                                style: pw.TextStyle(
                                  fontSize: isA3 ? 13 : 10,
                                  fontWeight: pw.FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                        pw.SizedBox(
                          width: isA3 ? 132 : 110,
                          height: isA3 ? 132 : 110,
                          child: pw.Center(
                            child: logoBytes == null
                                ? pw.SizedBox()
                                : pw.Image(
                                    pw.MemoryImage(logoBytes),
                                    width: isA3 ? 132 : 110,
                                    height: isA3 ? 132 : 110,
                                    fit: pw.BoxFit.contain,
                                  ),
                          ),
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 6),
                    pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        // Customer details stay together inside one box.
                        pw.SizedBox(
                          width: (contentWidth - 2) * 5 / 13,
                          child: pw.Container(
                            height: (isA3 ? 30 : 25) * 4,
                            padding: pw.EdgeInsets.all(cellPadding),
                            decoration: pw.BoxDecoration(
                              border: pw.Border.all(
                                width: 0.55,
                                color: PdfColors.black,
                              ),
                            ),
                            child: pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: [
                                pw.Text(
                                  'TO:',
                                  style: pw.TextStyle(
                                    fontSize: labelFont,
                                    fontWeight: pw.FontWeight.bold,
                                  ),
                                ),
                                pw.Text(
                                  q.customer,
                                  style: pw.TextStyle(fontSize: smallFont),
                                ),
                                pw.Text(
                                  q.address,
                                  style: pw.TextStyle(fontSize: smallFont),
                                ),
                                pw.Text(
                                  'Mobile:',
                                  style: pw.TextStyle(fontSize: smallFont),
                                ),
                                pw.Text(
                                  'GSTIN:',
                                  style: pw.TextStyle(fontSize: smallFont),
                                ),
                              ],
                            ),
                          ),
                        ),
                        pw.SizedBox(width: 2),
                        // Four columns with separate label and value rows, exactly
                        // like the reference image.
                        pw.SizedBox(
                          width: (contentWidth - 2) * 8 / 13,
                          child: pw.Table(
                            columnWidths: const {
                              0: pw.FlexColumnWidth(1.0),
                              1: pw.FlexColumnWidth(1.0),
                              2: pw.FlexColumnWidth(1.0),
                              3: pw.FlexColumnWidth(1.0),
                            },
                            children: [
                              pw.TableRow(children: [
                                referenceLabelCell('QUOTATION NO.'),
                                referenceLabelCell('QUOTATION DATE'),
                                referenceLabelCell('E-WAY BILL NO.'),
                                referenceLabelCell('E-WAY BILL DATED'),
                              ]),
                              pw.TableRow(children: [
                                referenceValueCell(q.quotationId),
                                referenceValueCell(q.date),
                                referenceValueCell(''),
                                referenceValueCell(''),
                              ]),
                              pw.TableRow(children: [
                                referenceLabelCell('PO NO.'),
                                referenceLabelCell('PO DATED'),
                                referenceLabelCell('DISPATCHED THRU'),
                                referenceLabelCell('VEHICLE NUMBER'),
                              ]),
                              pw.TableRow(children: [
                                referenceValueCell(''),
                                referenceValueCell(''),
                                referenceValueCell(''),
                                referenceValueCell(''),
                              ]),
                            ],
                          ),
                        ),
                      ],
                    ),
                    pw.Table(
                      columnWidths: q.showPrices
                          ? {
                              0: const pw.FixedColumnWidth(30),
                              1: const pw.FixedColumnWidth(62),
                              2: const pw.FlexColumnWidth(3),
                              3: const pw.FixedColumnWidth(48),
                              4: const pw.FixedColumnWidth(65),
                              5: const pw.FixedColumnWidth(42),
                              6: const pw.FixedColumnWidth(68),
                            }
                          : {
                               0: const pw.FixedColumnWidth(30),
                               1: const pw.FixedColumnWidth(60),
                               2: const pw.FlexColumnWidth(3),
                               3: const pw.FixedColumnWidth(48),
                               4: const pw.FixedColumnWidth(58),
                               5: const pw.FixedColumnWidth(65),
                             },
                      children: productRows,
                    ),
                    // Large blank writing area below the product table.
                    // Quantity is printed at the lower-right of this area,
                    // matching the supplied paper quotation.
                    pw.Container(
                      height: isA3 ? 125 : 92,
                      padding: pw.EdgeInsets.all(cellPadding),
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(width: 0.55),
                      ),
                      alignment: pw.Alignment.bottomRight,
                      child: pw.Text(
                        'Qty: ${q.items.fold<int>(0, (sum, item) => sum + item.quantity).toStringAsFixed(2)}',
                        style: pw.TextStyle(
                          fontSize: smallFont,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ),
                    if (q.showPrices) ...[
                      // Subtotal and total have their own row below the
                      // quantity writing area.
                      pw.Container(
                        alignment: pw.Alignment.centerRight,
                        child: pw.Container(
                          width: isA3 ? 235 : 195,
                          padding: pw.EdgeInsets.all(cellPadding),
                          decoration: pw.BoxDecoration(
                            border: pw.Border.all(width: 0.55),
                          ),
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                            children: [
                              _pdfTotalRow('Subtotal', q.subtotal),
                              if (q.additionalRent != 0)
                                _pdfTotalRow('Additional Rent', q.additionalRent),
                              _pdfTotalRow('Total', q.total, bold: true),
                            ],
                          ),
                        ),
                      ),
                      // Amount in words is a separate full-width box below
                      // the subtotal/total summary.
                      pw.Container(
                        width: contentWidth,
                        height: isA3 ? 38 : 31,
                        padding: pw.EdgeInsets.all(cellPadding),
                        alignment: pw.Alignment.centerLeft,
                        decoration: pw.BoxDecoration(
                          border: pw.Border.all(width: 0.55),
                        ),
                        child: pw.Text(
                          'Amount in Words: ${_amountInWords(q.total)}',
                          style: pw.TextStyle(fontSize: smallFont),
                        ),
                      ),
                    ],
                    pw.Row(
                      children: [
                        pw.SizedBox(
                          width: contentWidth / 2,
                          child: pw.Container(
                            height: isA3 ? 65 : 52,
                            padding: pw.EdgeInsets.all(cellPadding),
                            decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.55)),
                            child: pw.SizedBox(),
                          ),
                        ),
                        pw.SizedBox(
                          width: contentWidth / 2,
                          child: pw.Container(
                            height: isA3 ? 65 : 52,
                            padding: pw.EdgeInsets.all(cellPadding),
                            decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.55)),
                            alignment: pw.Alignment.center,
                            child: pw.Text(
                              'For ${q.branch.trim().isNotEmpty ? q.branch.trim() : 'VALARMATHI INDUSTRIES'}\n\n\nAuthorized Signatory',
                              textAlign: pw.TextAlign.center,
                              style: pw.TextStyle(fontSize: smallFont, fontWeight: pw.FontWeight.bold),
                            ),
                          ),
                        ),
                      ],
                    ),
                    pw.Container(
                      padding: pw.EdgeInsets.fromLTRB(
                        isA3 ? 18 : 14,
                        isA3 ? 18 : 14,
                        isA3 ? 18 : 14,
                        isA3 ? 22 : 18,
                      ),
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(width: 0.55),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                        children: [
                          pw.Text(
                            'Terms and Conditions:',
                            style: pw.TextStyle(
                              fontSize: smallFont,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                          pw.SizedBox(height: isA3 ? 18 : 14),
                          pw.Text(
                            '1. Goods once delivered cannot be taken back.',
                            style: pw.TextStyle(fontSize: smallFont),
                          ),
                          pw.SizedBox(height: isA3 ? 18 : 14),
                          pw.Text(
                            '2. Interest @24% p.a. will be charged if the payment is not made within the stipulated time.',
                            style: pw.TextStyle(fontSize: smallFont),
                          ),
                        ],
                      ),
                    ),
                    pw.Container(
                      height: isA3 ? 48 : 40,
                      alignment: pw.Alignment.center,
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(width: 0.55),
                      ),
                      child: pw.Text(
                        'Thanks for doing business with us !!',
                        style: pw.TextStyle(
                          fontSize: isA3 ? 13 : 10,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );

        bytes = await pdfDocument.save();
      } else {
        final document = loadDocxDocument();

        document.addHeading(text: 'VALARMATHI INDUSTRIES', level: 1);
        document.addHeading(text: 'QUOTATION', level: 2);

        void addLine(String label, String value) {
          document.addParagraph(text: '$label: $value');
        }

        addLine('Quotation Number', q.quotationId);
        addLine('Sales Order Number', q.salesOrderNo);
        addLine('Customer', q.customer);
        addLine('Branch', q.branch);
        addLine('Address', q.address);
        addLine('Quotation Date', q.date);
        addLine('Valid Until', q.validUntil);
        addLine('Status', q.status);
        addLine(
          'Quotation Type',
          q.showPrices ? 'With Price' : 'Without Price',
        );

        document.addHeading(text: 'PRODUCT DETAILS', level: 2);

        for (final item in q.items) {
          if (q.showPrices) {
            addLine(
              item.product,
              'HSN/SAC: ${item.hsnSac} | '
              'Quantity: ${item.quantity} | '
              'Rate: Rs. ${item.rate.toStringAsFixed(2)} | '
              'Gross Amount: Rs. ${item.grossAmount.toStringAsFixed(2)} | '
              'Advance: Rs. ${item.advance.toStringAsFixed(2)} | '
              'Discount: ${item.discountInput} '
              '(Rs. ${item.discount.toStringAsFixed(2)}) | '
              'Rent: Rs. ${item.rent.toStringAsFixed(2)} | '
              '${item.empty} | '
              'Amount: Rs. ${item.total.toStringAsFixed(2)}',
            );
          } else {
            addLine(
              item.product,
              'HSN/SAC: ${item.hsnSac} | Quantity: ${item.quantity} | '
              'Discount: ${item.discountInput} | Colour: ${item.colourName}',
            );
          }
        }

        if (q.showPrices) {
          document.addHeading(text: 'QUOTATION SUMMARY', level: 2);

          addLine('Subtotal', 'Rs. ${q.subtotal.toStringAsFixed(2)}');

          if (q.includeGst) {
            addLine('GST (${q.gstRate}%)', 'Rs. ${q.gst.toStringAsFixed(2)}');
          }

          addLine(
            'Additional Rent',
            'Rs. ${q.additionalRent.toStringAsFixed(2)}',
          );

          addLine('Grand Total', 'Rs. ${q.total.toStringAsFixed(2)}');
        }

        final builder = BytesBuilder();
        document.save(builder);
        bytes = builder.takeBytes();
      }

      if (print) {
        if (!asPdf) {
          throw Exception('Print is available only for PDF.');
        }
        await Printing.layoutPdf(onLayout: (_) async => bytes);
        return;
      }
      final extension = asPdf ? 'pdf' : 'docx';
      final pdfPageSize = asPdf ? _lastQuotationPageSize : null;

      final mimeType = asPdf
          ? 'application/pdf'
          : 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';

      final savedFile = await FilePicker.saveFile(
        dialogTitle: 'Save ${q.quotationId}',
        fileName: asPdf
            ? '${q.quotationId}_${pdfPageSize ?? 'A4'}.$extension'
            : '${q.quotationId}.$extension',
        bytes: bytes,
        mimeType: mimeType,
      );

      if (!mounted) return;

      if (savedFile != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${q.quotationId}.$extension saved successfully.'),
            backgroundColor: _green,
          ),
        );
      }
    } catch (e, stackTrace) {
      debugPrint('Quotation export error: $e');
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
  pw.TableRow _pdfInfoRow(
    String label1,
    String value1,
    String label2,
    String value2,
  ) {
    pw.Widget cell(String label, String value) => pw.Padding(
      padding: const pw.EdgeInsets.all(5),
      child: pw.RichText(
        text: pw.TextSpan(
          children: [
            pw.TextSpan(
              text: '$label: ',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            ),
            pw.TextSpan(text: value),
          ],
        ),
      ),
    );
    return pw.TableRow(children: [cell(label1, value1), cell(label2, value2)]);
  }

  pw.Widget _pdfTotalRow(String label, double amount, {bool bold = false}) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          label,
          style: pw.TextStyle(
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
        pw.Text(
          'Rs. ${amount.toStringAsFixed(2)}',
          style: pw.TextStyle(
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
      ],
    );
  }

  String _amountInWords(double amount) {
    // Indian numbering format: crore, lakh, thousand and hundred.
    const ones = <String>[
      '', 'One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven', 'Eight',
      'Nine', 'Ten', 'Eleven', 'Twelve', 'Thirteen', 'Fourteen', 'Fifteen',
      'Sixteen', 'Seventeen', 'Eighteen', 'Nineteen',
    ];
    const tens = <String>[
      '', '', 'Twenty', 'Thirty', 'Forty', 'Fifty', 'Sixty', 'Seventy',
      'Eighty', 'Ninety',
    ];

    String underThousand(int number) {
      final parts = <String>[];
      if (number >= 100) {
        parts.add('${ones[number ~/ 100]} Hundred');
        number %= 100;
      }
      if (number >= 20) {
        final ten = tens[number ~/ 10];
        final unit = ones[number % 10];
        parts.add(unit.isEmpty ? ten : '$ten $unit');
      } else if (number > 0) {
        parts.add(ones[number]);
      }
      return parts.join(' ');
    }

    String indianNumberWords(int number) {
      if (number == 0) return 'Zero';
      final parts = <String>[];
      if (number >= 10000000) {
        parts.add('${underThousand(number ~/ 10000000)} Crore');
        number %= 10000000;
      }
      if (number >= 100000) {
        parts.add('${underThousand(number ~/ 100000)} Lakh');
        number %= 100000;
      }
      if (number >= 1000) {
        parts.add('${underThousand(number ~/ 1000)} Thousand');
        number %= 1000;
      }
      if (number > 0) parts.add(underThousand(number));
      return parts.join(' ');
    }

    final roundedPaise = (amount.abs() * 100).round();
    final whole = roundedPaise ~/ 100;
    final paise = roundedPaise % 100;
    final sign = amount < 0 ? 'Minus ' : '';
    final rupeesText = '$sign${indianNumberWords(whole)} Rupees';
    if (paise == 0) return '$rupeesText Only';
    return '$rupeesText and ${indianNumberWords(paise)} Paise Only';
  }

  // =====================================================
  // WHATSAPP AND EMAIL SHARING
  // =====================================================

  String buildQuotationMessage(Quotation q) {
    final buffer = StringBuffer();

    buffer.writeln('VALARMATHI INDUSTRIES');
    buffer.writeln('QUOTATION');
    buffer.writeln('--------------------------');
    buffer.writeln('Quotation No: ${q.quotationId}');

    if (q.salesOrderNo.trim().isNotEmpty) {
      buffer.writeln('Sales Order: ${q.salesOrderNo}');
    }

    buffer.writeln('Customer: ${q.customer}');
    buffer.writeln('Branch: ${q.branch}');
    buffer.writeln('Address: ${q.address}');
    buffer.writeln('Date: ${q.date}');
    buffer.writeln('Valid Until: ${q.validUntil}');
    buffer.writeln('Status: ${q.status}');
    buffer.writeln('');

    buffer.writeln('PRODUCT DETAILS');
    buffer.writeln('--------------------------');

    for (int i = 0; i < q.items.length; i++) {
      final item = q.items[i];

      buffer.writeln('${i + 1}. ${item.product}');
      buffer.writeln('   HSN/SAC: ${item.hsnSac}');
      buffer.writeln('   Quantity: ${item.quantity}');

      if (!q.showPrices) {
        buffer.writeln('   Discount: ${item.discountInput}');
        buffer.writeln('   Colour: ${item.colourName}');
      }

      if (q.showPrices) {
        buffer.writeln('   Rate: Rs. ${item.rate.toStringAsFixed(2)}');
        buffer.writeln(
          '   Gross Amount: Rs. ${item.grossAmount.toStringAsFixed(2)}',
        );
        buffer.writeln('   Advance: Rs. ${item.advance.toStringAsFixed(2)}');
        buffer.writeln(
          '   Discount: ${item.discountInput} '
          '(Rs. ${item.discount.toStringAsFixed(2)})',
        );
        buffer.writeln('   Rent: Rs. ${item.rent.toStringAsFixed(2)}');
        if (item.empty.isNotEmpty) buffer.writeln('   ${item.empty}');
        buffer.writeln('   Amount: Rs. ${item.total.toStringAsFixed(2)}');
      }
      buffer.writeln('');
    }

    if (q.showPrices) {
      buffer.writeln('Subtotal: Rs. ${q.subtotal.toStringAsFixed(2)}');

      if (q.includeGst) {
        buffer.writeln('GST (${q.gstRate}%): Rs. ${q.gst.toStringAsFixed(2)}');
      } else {
        buffer.writeln('GST: Not Applicable');
      }

      buffer.writeln(
        'Additional Rent: Rs. ${q.additionalRent.toStringAsFixed(2)}',
      );

      buffer.writeln('Total: Rs. ${q.total.toStringAsFixed(2)}');
    } else {
      buffer.writeln('Quotation Type: Without Price');
    }

    return buffer.toString();
  }

  Future<void> shareQuotationWhatsApp(Quotation q) async {
    try {
      final uri = Uri.https('wa.me', '/', {'text': buildQuotationMessage(q)});

      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to open WhatsApp.')),
        );
      }
    } catch (e) {
      debugPrint('Quotation WhatsApp Error: $e');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('WhatsApp sharing failed.')),
        );
      }
    }
  }

  Future<void> emailQuotation(Quotation q) async {
    try {
      final uri = Uri(
        scheme: 'mailto',
        queryParameters: {
          'subject': 'Quotation ${q.quotationId}',
          'body': buildQuotationMessage(q),
        },
      );

      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to open Email application.')),
        );
      }
    } catch (e) {
      debugPrint('Quotation Email Error: $e');

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Email sharing failed.')));
      }
    }
  }
  // =====================================================
  // VIEW QUOTATION
  // =====================================================

  void _showDetails(Quotation q) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          q.quotationId,
          style: const TextStyle(color: _teal, fontWeight: FontWeight.bold),
        ),
        content: SizedBox(
          width: (MediaQuery.of(context).size.width * 0.9).clamp(260.0, 520.0).toDouble(),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _detailRow('Sales Order', q.salesOrderNo),
                _detailRow('Customer', q.customer),
                _detailRow('Branch', q.branch),
                _detailRow('Address', q.address),
                _detailRow('Date', q.date),
                _detailRow('Valid Until', q.validUntil),
                _detailRow(
                  'Type',
                  q.showPrices ? 'With Price' : 'Without Price',
                ),
                const Divider(height: 24),
                const Text(
                  'Products',
                  style: TextStyle(
                    color: _teal,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 8),
                ...q.items.map(
                  (item) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.product,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: _darkText,
                          ),
                        ),
                        _detailRow('HSN/SAC', item.hsnSac),
                        _detailRow('Quantity', item.quantity.toString()),
                        if (q.showPrices) ...[
                          _detailRow('Rate', _money(item.rate)),
                          _detailRow('Gross Amount', _money(item.grossAmount)),
                          _detailRow('Advance', _money(item.advance)),
                          _detailRow(
                            'Discount',
                            '${item.discountInput.isEmpty ? "0" : item.discountInput} '
                                '(${_money(item.discount)})',
                          ),
                          _detailRow('Rent', _money(item.rent)),
                          if (item.empty.isNotEmpty) _detailRow('', item.empty),
                          _detailRow('Amount', _money(item.total)),
                        ],
                        const Divider(),
                      ],
                    ),
                  ),
                ),
                if (q.showPrices) ...[
                  const Divider(height: 24),
                  _detailRow('Subtotal', _money(q.subtotal)),
                  if (q.includeGst)
                    _detailRow('GST (${q.gstRate}%)', _money(q.gst)),
                  _detailRow('Additional Rent', _money(q.additionalRent)),
                  const SizedBox(height: 8),
                  Text(
                    'Grand Total: ${_money(q.total)}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: _teal,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close', style: TextStyle(color: _teal)),
          ),
        ],
      ),
    );
  }

  static Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 125,
            child: Text(
              '$label:',
              style: const TextStyle(
                color: _greyText,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(color: _darkText)),
          ),
        ],
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'accepted':
        return _green;
      case 'sent':
        return _blue;
      case 'rejected':
      case 'expired':
        return Colors.red;
      default:
        return Colors.orange;
    }
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  // =====================================================
  // MAIN SCREEN UI
  // =====================================================

  @override
  Widget build(BuildContext context) {
    final list = filteredQuotations;

    return Scaffold(
      backgroundColor: _background,

      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.deepBlue,
        title: const Text(
          'Quotations',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 20,
            color: AppColors.deepBlue,
          ),
        ),
        actions: [
          // Open quotation header and document settings.
          IconButton(
            tooltip: 'Quotation Settings',
            icon: const Icon(
              Icons.settings,
              color: AppColors.deepBlue,
              size: 25,
            ),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const QuotationSettingsScreen(),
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
        backgroundColor: _tealGreen,
        foregroundColor: Colors.white,
        elevation: 3,
        icon: const Icon(Icons.add),
        label: const Text(
          'Create Quotation',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: _teal))
          : Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: searchController,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            hintText: 'Search quotation / SO / customer',
                            hintStyle: const TextStyle(color: _greyText),
                            prefixIcon: const Icon(Icons.search, color: _teal),
                            filled: true,
                            fillColor: Colors.white,
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 15,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(13),
                              borderSide: const BorderSide(color: _border),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(13),
                              borderSide: const BorderSide(color: _border),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(13),
                              borderSide: const BorderSide(
                                color: _teal,
                                width: 1.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 13,
                        ),
                        decoration: BoxDecoration(
                          color: _lightTeal,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: _teal.withOpacity(0.15)),
                        ),
                        child: Column(
                          children: [
                            Text(
                              '${quotations.length}',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: _teal,
                              ),
                            ),
                            const Text(
                              'Total',
                              style: TextStyle(fontSize: 11, color: _greyText),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Expanded(
                    child: list.isEmpty
                        ? Center(
                            child: Container(
                              width: (MediaQuery.of(context).size.width * 0.9).clamp(260.0, 360.0).toDouble(),
                              padding: const EdgeInsets.all(28),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: _border),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.request_quote_outlined,
                                    size: 55,
                                    color: _teal,
                                  ),
                                  const SizedBox(height: 14),
                                  const Text(
                                    'No Quotations Found',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: _darkText,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'Create a quotation from an existing Sales Order.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: _greyText),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView.builder(
                            itemCount: list.length,
                            itemBuilder: (context, index) {
                              final q = list[index];

                              return Card(
                                color: Colors.white,
                                elevation: 1,
                                margin: const EdgeInsets.only(bottom: 13),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15),
                                  side: const BorderSide(color: _border),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(10),
                                            decoration: BoxDecoration(
                                              color: _lightTeal,
                                              borderRadius:
                                                  BorderRadius.circular(11),
                                            ),
                                            child: const Icon(
                                              Icons.request_quote_outlined,
                                              color: _teal,
                                              size: 23,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  q.quotationId,
                                                  style: const TextStyle(
                                                    fontSize: 17,
                                                    fontWeight: FontWeight.bold,
                                                    color: _teal,
                                                  ),
                                                ),
                                                const SizedBox(height: 3),
                                                Text(
                                                  'Sales Order: ${q.salesOrderNo}',
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color: _greyText,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 11,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: _statusColor(q.status)
                                                  .withOpacity(0.10),
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                            ),
                                            child: Text(
                                              q.status,
                                              style: TextStyle(
                                                color: _statusColor(q.status),
                                                fontWeight: FontWeight.bold,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ),
                                          PopupMenuButton<String>(
                                            onSelected: (value) {
                                              if (value == 'view') {
                                                _showDetails(q);
                                              } else if (value == 'edit') {
                                                _openForm(existing: q);
                                              } else if (value == 'whatsapp') {
                                                shareQuotationWhatsApp(q);
                                              } else if (value == 'email') {
                                                emailQuotation(q);
                                              } else if (value == 'delete') {
                                                _deleteQuotation(q);
                                              }
                                            },
                                            itemBuilder: (_) => const [
                                              PopupMenuItem(
                                                value: 'view',
                                                child: Text('View Details'),
                                              ),
                                              PopupMenuItem(
                                                value: 'edit',
                                                child: Text('Edit'),
                                              ),
                                              PopupMenuItem(
                                                value: 'whatsapp',
                                                child: Row(
                                                  children: [
                                                    Icon(
                                                      Icons.chat,
                                                      color: Colors.green,
                                                    ),
                                                    SizedBox(width: 10),
                                                    Text('WhatsApp'),
                                                  ],
                                                ),
                                              ),
                                              PopupMenuItem(
                                                value: 'email',
                                                child: Row(
                                                  children: [
                                                    Icon(
                                                      Icons.email_outlined,
                                                      color: Colors.blue,
                                                    ),
                                                    SizedBox(width: 10),
                                                    Text('Email'),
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
                                      const SizedBox(height: 15),
                                      const Divider(height: 1),
                                      const SizedBox(height: 13),
                                      if (widget.currentUser.isOwner &&
                                          q.createdByName.isNotEmpty) ...[
                                        _detailRow(
                                          'Created By',
                                          q.createdByName,
                                        ),
                                        const SizedBox(height: 8),
                                      ],
                                      Row(
                                        children: [
                                          const Icon(
                                            Icons.business_outlined,
                                            color: _greyText,
                                            size: 18,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              q.customer,
                                              style: const TextStyle(
                                                color: _darkText,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          const Icon(
                                            Icons.account_tree_outlined,
                                            color: _greyText,
                                            size: 18,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              q.branch,
                                              style: const TextStyle(
                                                color: _greyText,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 13),
                                      Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: _background,
                                          borderRadius: BorderRadius.circular(
                                            11,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  const Text(
                                                    'Quotation Value',
                                                    style: TextStyle(
                                                      color: _greyText,
                                                      fontSize: 11,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Text(
                                                    q.showPrices
                                                        ? _money(q.total)
                                                        : 'Price hidden',
                                                    style: const TextStyle(
                                                      color: _teal,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 17,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Container(
                                              width: 1,
                                              height: 34,
                                              color: _border,
                                            ),
                                            const SizedBox(width: 14),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  const Text(
                                                    'Valid Until',
                                                    style: TextStyle(
                                                      color: _greyText,
                                                      fontSize: 11,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Text(
                                                    q.validUntil,
                                                    style: const TextStyle(
                                                      color: _darkText,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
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
// QUOTATION FULL PAGE FORM
// =====================================================

class QuotationFormPage extends StatefulWidget {
  final AppUser currentUser;
  final List<SalesOrder> salesOrders;
  final Quotation? existing;
  final String quotationNumber;
  final Future<void> Function(Quotation quotation, {required bool asPdf})
  onExport;
  final Future<void> Function(Quotation quotation) onPrint;
  const QuotationFormPage({
    super.key,
    required this.currentUser,
    required this.salesOrders,
    required this.existing,
    required this.quotationNumber,
    required this.lockedAccount,
    this.initialSalesOrderId,
    required this.onExport,
    required this.onPrint,
  });

  final String? lockedAccount;
  final String? initialSalesOrderId;

  @override
  State<QuotationFormPage> createState() => _QuotationFormPageState();
}

class _QuotationFormPageState extends State<QuotationFormPage> {
  String? selectedOrderId;

  /// Business account chosen for this quotation ('' = none yet, Overall view only).
  String accountFilter = '';

  List<SalesOrder> get orders => accountFilter.isEmpty
      ? widget.salesOrders
      : widget.salesOrders.where((o) => o.branch == accountFilter).toList();

  List<String> get accountNames => widget.currentUser.accounts
      .where((a) => !a.isOverall)
      .map((a) => a.name)
      .toList();
  String status = 'Draft';

  bool showPrices = true;
  bool includeGst = false;

  final gstController = TextEditingController(text: '0');
  final rentController = TextEditingController(text: '0');
  final validUntilController = TextEditingController();
  final amountPaidController = TextEditingController(text: '0');
  final toAddressController = TextEditingController();

  List<BankAccountOption> banks = [];
  String bankAccountId = '';
  String paymentMethod = 'Cash';
  static const List<String> _paymentMethods = [
    'Cash',
    'UPI',
    'Card',
    'Bank Transfer',
    'Cheque',
  ];

  List<QuotationLine> items = [];

  SalesOrder? get selectedOrder {
    for (final order in widget.salesOrders) {
      if (salesOrderKey(order) == selectedOrderId) return order;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();

    final old = widget.existing;
    accountFilter = old?.branch ?? widget.lockedAccount ?? '';

    if (old != null) {
      selectedOrderId = findSalesOrderKey(
        widget.salesOrders,
        old.salesOrderNo,
        old.branch,
      );

      status = old.status;
      showPrices = old.showPrices;
      includeGst = old.includeGst;
      gstController.text = old.gstRate.toString();
      rentController.text = old.additionalRent.toString();
      validUntilController.text = old.validUntil;
      toAddressController.text = old.address;
      bankAccountId = old.bankAccountId;
      amountPaidController.text = old.amountPaid == 0
          ? '0'
          : old.amountPaid.toString();
      if (old.paymentMethod.isNotEmpty) paymentMethod = old.paymentMethod;

      items = old.items
          .map(
            (e) => QuotationLine(
              product: e.product,
              hsnSac: e.hsnSac,
              quantity: e.quantity,
              rate: e.rate,
              advance: e.advance,
              discount: e.discount,
              discountInput: e.discountInput,
              rent: e.rent,
              empty: e.empty,
              colourName: e.colourName,
            ),
          )
          .toList();
    } else if (widget.initialSalesOrderId != null) {
      selectedOrderId = findSalesOrderKey(
        widget.salesOrders,
        widget.initialSalesOrderId,
      );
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
        // First bank account is the default for a new quotation.
        if (bankAccountId.isEmpty && list.isNotEmpty) {
          bankAccountId = list.first.id;
        }
        if (!list.any((b) => b.id == bankAccountId)) {
          bankAccountId = list.isNotEmpty ? list.first.id : '';
        }
      });
    }).catchError((_) {});
  }

  bool _banksRequested = false;

  Widget _priceModeButton({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return selected
        ? FilledButton.icon(
            onPressed: onTap,
            icon: Icon(icon, size: 18),
            label: Text(label),
            style: FilledButton.styleFrom(
              backgroundColor: _teal,
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 34),
            ),
          )
        : OutlinedButton.icon(
            onPressed: onTap,
            icon: Icon(icon, size: 18),
            label: Text(label),
            style: OutlinedButton.styleFrom(
              foregroundColor: _teal,
              side: const BorderSide(color: _teal),
              minimumSize: const Size(0, 34),
            ),
          );
  }

  /// Product price in a QUOTATION = the product's quotation price (when the
  /// product is in the catalogue). Otherwise the Sales Order rate is kept.
  Future<void> _applyQuotationPrices() async {
    for (final item in items) {
      final found = await LookupsService.productByCode(item.product);
      if (found != null && found.quotationPrice > 0) {
        item.rate = found.quotationPrice;
        if (item.hsnSac.isEmpty) item.hsnSac = found.hsnCode;
      }
    }
    if (mounted) setState(() {});
  }

  void _loadSalesOrder(SalesOrder order) {
    toAddressController.text = order.address;
    setState(() {
      selectedOrderId = salesOrderKey(order);

      items = order.items
          .map(
            (item) => QuotationLine(
              product: item.product,
              hsnSac: item.hsn,
              quantity: item.quantity,
              rate: item.rate,
            ),
          )
          .toList();
    });
    _applyQuotationPrices();
  }

  double get subtotal => items.fold(0, (sum, item) => sum + item.total);

  double get gstAmount {
    final rate = double.tryParse(gstController.text) ?? 0;
    return includeGst ? subtotal * rate / 100 : 0;
  }

  double get total =>
      subtotal + gstAmount + (double.tryParse(rentController.text) ?? 0);

  String money(double value) => '\u20B9${value.toStringAsFixed(2)}';

  InputDecoration _decoration(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: const TextStyle(color: _greyText),
      filled: true,
      fillColor: _background,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: const BorderSide(color: _border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: const BorderSide(color: _border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: const BorderSide(color: _teal, width: 1.5),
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
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: _border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: _lightTeal,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: _teal, size: 21),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: _teal,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 17),
            child,
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 135,
            child: Text(
              '$label:',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: _greyText,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '-' : value,
              style: const TextStyle(
                color: _darkText,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _totalRow(String label, double amount, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: bold ? _teal : _greyText,
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              fontSize: bold ? 16 : 14,
            ),
          ),
          Text(
            money(amount),
            style: TextStyle(
              color: bold ? _teal : _darkText,
              fontWeight: bold ? FontWeight.bold : FontWeight.w500,
              fontSize: bold ? 18 : 14,
            ),
          ),
        ],
      ),
    );
  }

  // =====================================================
  // VALID UNTIL DATE PICKER
  // =====================================================

  Future<void> _pickValidUntilDate() async {
    DateTime initialDate = DateTime.now();

    final currentValue = validUntilController.text.trim();

    if (currentValue.isNotEmpty) {
      try {
        const months = [
          'Jan',
          'Feb',
          'Mar',
          'Apr',
          'May',
          'Jun',
          'Jul',
          'Aug',
          'Sep',
          'Oct',
          'Nov',
          'Dec',
        ];

        final parts = currentValue.split(' ');

        if (parts.length == 3) {
          final day = int.parse(parts[0]);
          final month = months.indexOf(parts[1]) + 1;
          final year = int.parse(parts[2]);

          if (month > 0) {
            final parsed = DateTime(year, month, day);

            if (parsed.day == day &&
                parsed.month == month &&
                parsed.year == year) {
              initialDate = parsed;
            }
          }
        }
      } catch (_) {
        initialDate = DateTime.now();
      }
    }

    final today = DateUtils.dateOnly(DateTime.now());

    final selectedDate = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: initialDate.isBefore(today) ? initialDate : today,
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF0757A6),
              onPrimary: Colors.white,
              onSurface: Color(0xFF172033),
            ),
            datePickerTheme: const DatePickerThemeData(
              todayBorder: BorderSide(color: Color(0xFF0757A6)),
            ),
          ),
          child: Transform.scale(scale: 0.85, child: child!),
        );
      },
    );

    if (selectedDate != null) {
      const months = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ];

      validUntilController.text =
          '${selectedDate.day.toString().padLeft(2, '0')} '
          '${months[selectedDate.month - 1]} '
          '${selectedDate.year}';
    }
  }

  String _monthName(int month) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    return months[month - 1];
  }

  // =====================================================
  // SAVE QUOTATION
  // =====================================================

  Quotation? _buildQuotation() {
    final order = selectedOrder;
    if (order == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a Sales Order.'),
          backgroundColor: Colors.orange,
        ),
      );
      return null;
    }
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No products found in this Sales Order.'),
          backgroundColor: Colors.orange,
        ),
      );
      return null;
    }
    final gstRate = double.tryParse(gstController.text) ?? 0;
    final rent = double.tryParse(rentController.text) ?? 0;
    if (gstRate < 0 || rent < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('GST and Additional Rent cannot be negative.'),
          backgroundColor: Colors.red,
        ),
      );
      return null;
    }
    final amountPaid = double.tryParse(amountPaidController.text.trim()) ?? 0;
    if (status == 'Partially Paid' &&
        (amountPaid <= 0 || amountPaid >= total - 0.005)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Partially Paid: enter an Amount Paid more than 0 and less than the total.',
          ),
          backgroundColor: Colors.red,
        ),
      );
      return null;
    }
    if (amountPaid > 0 && (status == 'Draft' || status == 'Cancelled')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Set the Status to Confirmed / Partially Paid / Paid to record a payment.',
          ),
          backgroundColor: Colors.red,
        ),
      );
      return null;
    }
    if (amountPaid < 0 || amountPaid > total + 0.005) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Amount paid must be between 0 and the quotation total.'),
          backgroundColor: Colors.red,
        ),
      );
      return null;
    }
    for (final item in items) {
      final grossAmount = item.grossAmount;
      final discountInput = item.discountInput.trim();

      bool invalidDiscount = false;

      if (discountInput.isNotEmpty) {
        if (discountInput.endsWith('%')) {
          final percentage = double.tryParse(
            discountInput.substring(0, discountInput.length - 1).trim(),
          );

          invalidDiscount =
              percentage == null || percentage < 0 || percentage > 100;
        } else {
          final amount = double.tryParse(discountInput);

          invalidDiscount = amount == null || amount < 0;
        }
      }

      if (item.advance < 0 ||
          item.rent < 0 ||
          invalidDiscount ||
          item.discount < 0 ||
          item.advance + item.discount > grossAmount) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Check Advance, Discount and Rent for ${item.product}.',
            ),
            backgroundColor: Colors.red,
          ),
        );
        return null;
      }
    }
    int? accountId = order.accountId;
    for (final a in widget.currentUser.accounts) {
      if (accountId == null && a.name == order.branch) accountId = a.id;
    }
    return Quotation(
      quotationId: widget.quotationNumber,
      salesOrderNo: order.orderId,
      customer: order.customer,
      branch: order.branch,
      address: toAddressController.text.trim().isEmpty
          ? order.address
          : toAddressController.text.trim(),
      date: DateTime.now().toString().substring(0, 10),
      validUntil: validUntilController.text.trim().isEmpty
          ? 'Not specified'
          : validUntilController.text.trim(),
      status: status,
      showPrices: showPrices,
      includeGst: includeGst,
      gstRate: gstRate,
      additionalRent: rent,
      createdByUserId: widget.existing?.createdByUserId.isNotEmpty == true
          ? widget.existing!.createdByUserId
          : widget.currentUser.id,
      createdByName: widget.existing?.createdByName.isNotEmpty == true
          ? widget.existing!.createdByName
          : widget.currentUser.fullName,
      items: items,
    )
      ..accountId = accountId
      ..bankAccountId = bankAccountId
      ..amountPaid = amountPaid
      ..paymentMethod = paymentMethod;
  }

  /// PDF / Print: ask first whether the quotation should be saved.
  Future<void> _output({required bool print}) async {
    final quotation = _buildQuotation();
    if (quotation == null) return;
    final choice = await askSaveBeforeOutput(context, 'quotation');
    if (choice == null || !mounted) return;
    if (choice == 'save') {
      quotation.afterSave = print ? 'print' : 'pdf';
      Navigator.pop(context, quotation);
      return;
    }
    if (print) {
      await widget.onPrint(quotation);
    } else {
      await widget.onExport(quotation, asPdf: true);
    }
  }

  Future<void> _exportCurrentQuotation({required bool asPdf}) =>
      _output(print: false);

  Future<void> _printCurrentQuotation() => _output(print: true);

  void _save() {
    final quotation = _buildQuotation();
    if (quotation == null) return;
    Navigator.pop(context, quotation);
  }

  @override
  void dispose() {
    gstController.dispose();
    rentController.dispose();
    validUntilController.dispose();
    amountPaidController.dispose();
    toAddressController.dispose();
    super.dispose();
  }

  // =====================================================
  // FORM UI
  // =====================================================

  @override
  Widget build(BuildContext context) {
    final order = selectedOrder;

    return Scaffold(
      backgroundColor: _background,
      body: SafeArea(
        child: Column(
          children: [
            // HEADER
            Container(
              width: double.infinity,
              color: AppColors.background,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(
                      Icons.arrow_back,
                      color: AppColors.deepBlue,
                    ),
                  ),
                  const SizedBox(width: 7),
                  const Icon(
                    Icons.request_quote_outlined,
                    color: AppColors.deepBlue,
                    size: 27,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.existing == null
                              ? 'Create Quotation'
                              : 'Edit Quotation',
                          style: const TextStyle(
                            color: AppColors.deepBlue,
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          widget.quotationNumber,
                          style: TextStyle(
                            color: AppColors.deepBlue.withOpacity(0.7),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.lightBlueBackground,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Text(
                      'QUOTATION',
                      style: TextStyle(
                        color: AppColors.deepBlue,
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // FORM BODY
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 850),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // INTERNAL CREATOR INFORMATION
                          if (widget.existing == null ||
                              widget.currentUser.isOwner)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              margin: const EdgeInsets.only(bottom: 12),
                              decoration: BoxDecoration(
                                color: AppColors.primaryBlue.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: AppColors.primaryBlue.withOpacity(
                                    0.35,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.person_outline,
                                    color: AppColors.primaryBlue,
                                  ),
                                  const SizedBox(width: 10),
                                  const Text(
                                    'Created By:',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      widget
                                                  .existing
                                                  ?.createdByName
                                                  .isNotEmpty ==
                                              true
                                          ? widget.existing!.createdByName
                                          : widget.currentUser.fullName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ), // SALES ORDER DETAILS
                          _sectionCard(
                            title: 'Sales Order Details',
                            icon: Icons.shopping_cart_outlined,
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
                                  initialValue:
                                      orders.any((o) => salesOrderKey(o) == selectedOrderId)
                                      ? selectedOrderId
                                      : null,
                                  isExpanded: true,
                                  decoration: _decoration(
                                    'Select Sales Order Number',
                                  ),
                                  hint: const Text('Choose a Sales Order'),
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

                                    final selected = orders
                                        .firstWhere(
                                          (so) => salesOrderKey(so) == value,
                                        );

                                    _loadSalesOrder(selected);
                                  },
                                ),
                                if (order != null) ...[
                                  const SizedBox(height: 16),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(15),
                                    decoration: BoxDecoration(
                                      color: _lightTeal,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: _teal.withOpacity(0.12),
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'SELECTED SALES ORDER',
                                          style: TextStyle(
                                            color: _teal,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 11,
                                            letterSpacing: 0.5,
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        _infoRow('Customer', order.customer),
                                        _infoRow('Branch', order.branch),
                                        _infoRow('Address', order.address),
                                        _infoRow('Order Date', order.orderDate),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),

                          // QUOTATION TYPE
                          _sectionCard(
                            title: 'Quotation Type',
                            icon: Icons.price_change_outlined,
                            child: SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              activeTrackColor: _green,
                              title: Text(
                                showPrices ? 'With Price' : 'Without Price',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: _darkText,
                                ),
                              ),
                              subtitle: const Text(
                                'Turn off to hide rate and amount in quotation.',
                              ),
                              value: showPrices,
                              onChanged: (value) {
                                setState(() => showPrices = value);
                              },
                            ),
                          ),

                          // ADDRESSES + IMAGES
                          _sectionCard(
                            title: 'From & To Address',
                            icon: Icons.location_on_outlined,
                            child: DocumentBrandingCard(
                              toAddress: toAddressController,
                            ),
                          ),

                          // BANK ACCOUNT + PAYMENT
                          _sectionCard(
                            title: 'Bank Account & Payment',
                            icon: Icons.account_balance_outlined,
                            child: Column(
                              children: [
                                DropdownButtonFormField<String>(
                                  key: ValueKey('bank_${banks.length}_$bankAccountId'),
                                  initialValue: banks.any((b) => b.id == bankAccountId)
                                      ? bankAccountId
                                      : null,
                                  isExpanded: true,
                                  decoration: _decoration(
                                    'Bank Account',
                                    hint: banks.isEmpty
                                        ? 'No bank accounts found (run DB migration 009)'
                                        : 'Select bank account',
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
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: Padding(
                                      padding: const EdgeInsets.only(top: 8),
                                      child: Text(
                                        () {
                                          final b = banks.firstWhere(
                                            (x) => x.id == bankAccountId,
                                          );
                                          return 'Customer pays to: ${b.accountHolderName} | A/c ${b.accountNumber} | IFSC ${b.ifscCode} | ${b.branchName} (${b.accountType})';
                                        }(),
                                        style: const TextStyle(
                                          color: _greyText,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: amountPaidController,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: _decoration(
                                    'Amount Paid / Advance (\u20B9)',
                                    hint: '0 = nothing paid yet',
                                  ),
                                  onChanged: (_) => setState(() {}),
                                ),
                                const SizedBox(height: 12),
                                DropdownButtonFormField<String>(
                                  initialValue: paymentMethod,
                                  isExpanded: true,
                                  decoration: _decoration('Payment Method'),
                                  items: _paymentMethods
                                      .map(
                                        (m) => DropdownMenuItem(
                                          value: m,
                                          child: Text(m),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (v) => setState(
                                    () => paymentMethod = v ?? 'Cash',
                                  ),
                                ),
                                const SizedBox(height: 10),
                                _totalRow(
                                  'Balance to pay',
                                  (total - (double.tryParse(amountPaidController.text) ?? 0))
                                      .clamp(0, double.infinity)
                                      .toDouble(),
                                ),
                                const Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    'When an amount is entered, it is saved in the Payments page '
                                    '(Paid / Partially paid) when you press Save Quotation.',
                                    style: TextStyle(color: _greyText, fontSize: 12.5),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // PRODUCTS
                          _sectionCard(
                            title: 'Products from Sales Order',
                            icon: Icons.inventory_2_outlined,
                            child: items.isEmpty
                                ? Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(22),
                                    decoration: BoxDecoration(
                                      color: _background,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Column(
                                      children: [
                                        Icon(
                                          Icons.inventory_2_outlined,
                                          color: _greyText,
                                          size: 35,
                                        ),
                                        SizedBox(height: 8),
                                        Text(
                                          'Select a Sales Order to load products.',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(color: _greyText),
                                        ),
                                      ],
                                    ),
                                  )
                                : Column(
                                    children: items.asMap().entries.map((
                                      entry,
                                    ) {
                                      final index = entry.key;
                                      final item = entry.value;

                                      return Container(
                                        width: double.infinity,
                                        margin: const EdgeInsets.only(
                                          bottom: 12,
                                        ),
                                        padding: const EdgeInsets.all(14),
                                        decoration: BoxDecoration(
                                          color: _background,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(color: _border),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Container(
                                                  width: 30,
                                                  height: 30,
                                                  alignment: Alignment.center,
                                                  decoration: BoxDecoration(
                                                    color: _teal,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          8,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    '${index + 1}',
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 10),
                                                Expanded(
                                                  child: Text(
                                                    item.product,
                                                    style: const TextStyle(
                                                      color: _darkText,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 15,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 12),
                                            _infoRow('HSN/SAC', item.hsnSac),
                                            _infoRow(
                                              'Quantity',
                                              item.quantity.toString(),
                                            ),
                                            if (showPrices) ...[
                                              _infoRow(
                                                'Rate',
                                                money(item.rate),
                                              ),
                                              const SizedBox(height: 12),
                                              // ADVANCE
                                              TextFormField(
                                                key: ValueKey('advance_$index'),
                                                initialValue: item.advance
                                                    .toString(),
                                                keyboardType:
                                                    const TextInputType.numberWithOptions(
                                                      decimal: true,
                                                    ),
                                                decoration: _decoration(
                                                  'Advance Amount (₹)',
                                                ),
                                                onChanged: (value) {
                                                  item.advance =
                                                      double.tryParse(value) ??
                                                      0;
                                                  setState(() {});
                                                },
                                              ),

                                              const SizedBox(height: 10),

                                              // DISCOUNT - AMOUNT OR PERCENTAGE
                                              TextFormField(
                                                key: ValueKey(
                                                  'discount_$index',
                                                ),
                                                initialValue:
                                                    item.discountInput,
                                                keyboardType:
                                                    TextInputType.text,
                                                decoration: _decoration(
                                                  'Discount (₹ or %)',
                                                  hint: 'Example: 500 or 10%',
                                                ),
                                                onChanged: (value) {
                                                  item.discountInput = value;
                                                  item.discount = item
                                                      .calculateDiscount(value);
                                                  setState(() {});
                                                },
                                              ),

                                              const SizedBox(height: 10),

                                              // PRODUCT RENT
                                              TextFormField(
                                                key: ValueKey(
                                                  'product_rent_$index',
                                                ),
                                                initialValue: item.rent
                                                    .toString(),
                                                keyboardType:
                                                    const TextInputType.numberWithOptions(
                                                      decimal: true,
                                                    ),
                                                decoration: _decoration(
                                                  'Rent Amount (₹)',
                                                ),
                                                onChanged: (value) {
                                                  item.rent =
                                                      double.tryParse(value) ??
                                                      0;
                                                  setState(() {});
                                                },
                                              ),
                                              const SizedBox(height: 10),
                                              TextFormField(
                                                key: ValueKey(
                                                  'product_empty_$index',
                                                ),
                                                initialValue: item.empty,
                                                decoration: _decoration(' '),
                                                onChanged: (value) {
                                                  item.empty = value;
                                                },
                                              ),
                                              const SizedBox(height: 10),

                                              Container(
                                                padding: const EdgeInsets.all(
                                                  11,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: _lightTeal,
                                                  borderRadius:
                                                      BorderRadius.circular(9),
                                                ),
                                                child: _totalRow(
                                                  'Item Total',
                                                  item.total,
                                                  bold: true,
                                                ),
                                              ),
                                            ] else ...[
                                              TextFormField(
                                                key: ValueKey('discount_without_price_$index'),
                                                initialValue: item.discountInput,
                                                decoration: _decoration(
                                                  'Discount (₹)',
                                                  hint: 'Enter discount amount, e.g. 1000',
                                                ),
                                                onChanged: (value) {
                                                  item.discountInput = value;
                                                  item.discount = item.calculateDiscount(value);
                                                  setState(() {});
                                                },
                                              ),
                                              const SizedBox(height: 10),
                                              TextFormField(
                                                key: ValueKey('colour_name_$index'),
                                                initialValue: item.colourName,
                                                decoration: _decoration(
                                                  'Colour',
                                                  hint: 'Enter colour (optional)',
                                                ),
                                                onChanged: (value) {
                                                  item.colourName = value;
                                                },
                                              ),
                                            ],
                                          ],
                                        ),
                                      );
                                    }).toList(),
                                  ),
                          ),

                          // TAX AND ADDITIONAL CHARGES
                          _sectionCard(
                            title: 'Tax & Additional Charges',
                            icon: Icons.receipt_long_outlined,
                            child: Column(
                              children: [
                                SwitchListTile(
                                  contentPadding: EdgeInsets.zero,
                                  activeTrackColor: _green,
                                  title: const Text(
                                    'Include GST',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: _darkText,
                                    ),
                                  ),
                                  value: includeGst,
                                  onChanged: (value) {
                                    setState(() => includeGst = value);
                                  },
                                ),
                                if (includeGst) ...[
                                  const SizedBox(height: 10),

                                  const Text(
                                    'Select GST Rate',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: _darkText,
                                    ),
                                  ),

                                  const SizedBox(height: 8),

                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [5, 12, 18, 28].map((rate) {
                                      final isSelected =
                                          double.tryParse(gstController.text) ==
                                          rate.toDouble();

                                      return ChoiceChip(
                                        label: Text('$rate%'),
                                        selected: isSelected,
                                        selectedColor: _green.withOpacity(0.2),
                                        onSelected: (_) {
                                          setState(() {
                                            gstController.text = rate
                                                .toString();
                                          });
                                        },
                                      );
                                    }).toList(),
                                  ),

                                  const SizedBox(height: 10),

                                  TextField(
                                    controller: gstController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    decoration: _decoration('GST Rate (%)'),
                                    onChanged: (_) => setState(() {}),
                                  ),
                                ],
                              ],
                            ),
                          ),

                          // VALIDITY AND STATUS
                          _sectionCard(
                            title: 'Validity & Status',
                            icon: Icons.event_available_outlined,
                            child: Column(
                              children: [
                                TextField(
                                  controller: validUntilController,
                                  readOnly: true,
                                  onTap: _pickValidUntilDate,
                                  decoration:
                                      _decoration(
                                        'Quotation Valid Until',
                                        hint: 'Select Valid Until Date',
                                      ).copyWith(
                                        suffixIcon: IconButton(
                                          onPressed: _pickValidUntilDate,
                                          icon: const Icon(
                                            Icons.calendar_month_outlined,
                                            color: Color(0xFF0757A6),
                                          ),
                                        ),
                                      ),
                                ),
                                const SizedBox(height: 14),
                                DropdownButtonFormField<String>(
                                  initialValue: status,
                                  isExpanded: true,
                                  decoration: _decoration('Quotation Status'),
                                  items:
                                      const [
                                        'Draft',
                                        'Confirmed',
                                        'Partially Paid',
                                        'Paid',
                                        'Cancelled',
                                      ].map((value) {
                                        return DropdownMenuItem(
                                          value: value,
                                          child: Text(value),
                                        );
                                      }).toList(),
                                  onChanged: (value) {
                                    if (value != null) {
                                      setState(() {
                                        status = value;
                                        // Paid -> the full quotation total is received.
                                        if (value == 'Paid') {
                                          amountPaidController.text =
                                              total.toStringAsFixed(2);
                                        }
                                      });
                                    }
                                  },
                                ),
                              ],
                            ),
                          ),

                          // QUOTATION SUMMARY
                          if (showPrices)
                            _sectionCard(
                              title: 'Quotation Summary',
                              icon: Icons.calculate_outlined,
                              child: Column(
                                children: [
                                  _infoRow(
                                    'Total Quantity',
                                    items
                                        .fold<int>(
                                          0,
                                          (sum, item) => sum + item.quantity,
                                        )
                                        .toString(),
                                  ),
                                  _infoRow(
                                    'Rate per Quantity',
                                    money(
                                      items.fold<double>(
                                            0,
                                            (sum, item) =>
                                                sum + item.grossAmount,
                                          ) /
                                          (items.fold<int>(
                                                    0,
                                                    (sum, item) =>
                                                        sum + item.quantity,
                                                  ) ==
                                                  0
                                              ? 1
                                              : items.fold<int>(
                                                  0,
                                                  (sum, item) =>
                                                      sum + item.quantity,
                                                )),
                                    ),
                                  ),
                                  _infoRow(
                                    'Gross Amount',
                                    money(
                                      items.fold<double>(
                                        0,
                                        (sum, item) => sum + item.grossAmount,
                                      ),
                                    ),
                                  ),
                                  _infoRow(
                                    'Discount',
                                    '-${money(items.fold<double>(0, (sum, item) => sum + item.discount))}',
                                  ),
                                  _infoRow(
                                    'Advance Amount',
                                    '-${money(items.fold<double>(0, (sum, item) => sum + item.advance))}',
                                  ),
                                  _infoRow(
                                    'Product Rent',
                                    '+${money(items.fold<double>(0, (sum, item) => sum + item.rent))}',
                                  ),
                                  const Divider(height: 20),
                                  _totalRow(
                                    'Product Amount',
                                    subtotal,
                                    bold: true,
                                  ),
                                  if (includeGst)
                                    _infoRow('GST', '+${money(gstAmount)}'),
                                  if ((double.tryParse(rentController.text) ?? 0) >
                                      0)
                                    _infoRow(
                                      'Rent',
                                      '+${money(double.tryParse(rentController.text) ?? 0)}',
                                    ),
                                  const Divider(height: 20),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(13),
                                    decoration: BoxDecoration(
                                      color: _lightTeal,
                                      borderRadius: BorderRadius.circular(11),
                                    ),
                                    child: _totalRow(
                                      'Grand Total',
                                      total,
                                      bold: true,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // BOTTOM ACTION BUTTONS
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                border: const Border(top: BorderSide(color: _border)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, -3),
                  ),
                ],
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 850),
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      SizedBox(
                        width: 130,
                        child: OutlinedButton.icon(
                          onPressed: () => _exportCurrentQuotation(asPdf: true),
                          icon: const Icon(
                            Icons.picture_as_pdf_outlined,
                            size: 18,
                          ),
                          label: const Text('PDF'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _teal,
                            side: const BorderSide(color: _teal),
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            minimumSize: const Size(0, 34),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 130,
                        child: _priceModeButton(
                          label: 'With Price',
                          icon: Icons.currency_rupee,
                          selected: showPrices,
                          onTap: () => setState(() => showPrices = true),
                        ),
                      ),
                      SizedBox(
                        width: 150,
                        child: _priceModeButton(
                          label: 'Without Price',
                          icon: Icons.visibility_off_outlined,
                          selected: !showPrices,
                          onTap: () => setState(() => showPrices = false),
                        ),
                      ),
                      SizedBox(
                        width: 130,
                        child: OutlinedButton.icon(
                          onPressed: _printCurrentQuotation,
                          icon: const Icon(Icons.print_outlined, size: 18),
                          label: const Text('Print'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _teal,
                            side: const BorderSide(color: _teal),
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            minimumSize: const Size(0, 34),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 180,
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _teal,
                            side: const BorderSide(color: _teal),
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            minimumSize: const Size(0, 34),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(11),
                            ),
                          ),
                          child: const Text(
                            'Cancel',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 180,
                        child: FilledButton.icon(
                          onPressed: _save,
                          icon: const Icon(Icons.save_outlined),
                          label: const Text('Save Quotation'),
                          style: FilledButton.styleFrom(
                            backgroundColor: _teal,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            minimumSize: const Size(0, 34),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(11),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
