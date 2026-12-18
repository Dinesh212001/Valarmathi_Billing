import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:docx_dart/docx_dart.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/network/api_client.dart';
import '../../models/auth/app_user.dart';
import '../../services/lookups_service.dart';
import '../../services/sales_orders_service.dart';

// ==========================================
// SALES ORDER ITEM MODEL
// ==========================================

class OrderItem {
  String product;
  String hsn;
  int quantity;
  double rate;

  OrderItem({
    required this.product,
    required this.hsn,
    required this.quantity,
    required this.rate,
  });

  double get total => quantity * rate;

  Map<String, dynamic> toJson() => {
    'product': product,
    'hsn': hsn,
    'quantity': quantity,
    'rate': rate,
  };

  factory OrderItem.fromJson(Map<String, dynamic> json) {
    return OrderItem(
      product: json['product']?.toString() ?? '',
      hsn: json['hsn']?.toString() ?? '',
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      rate: (json['rate'] as num?)?.toDouble() ?? 0,
    );
  }
}

// ==========================================
// SALES ORDER MODEL
// ==========================================

/// Order numbers repeat between accounts (SO-001 in every account), so a
/// drop-down must identify an order by account + number.
String salesOrderKey(SalesOrder o) => '${o.branch}|${o.orderId}';

/// Key of the order with this number (prefers the given account).
String? findSalesOrderKey(List<SalesOrder> list, String? orderNo, [String? branch]) {
  if (orderNo == null || orderNo.isEmpty) return null;
  SalesOrder? hit;
  for (final o in list) {
    if (o.orderId != orderNo) continue;
    if (branch != null && branch.isNotEmpty && o.branch == branch) return salesOrderKey(o);
    hit ??= o;
  }
  return hit == null ? null : salesOrderKey(hit);
}

class SalesOrder {
  /// Backend id (null until the order is saved on the server).
  int? id;
  String orderId;
  String customer;
  String branch; // business account name (e.g. Sri Valarmathi Industries)

  /// Business account id chosen in the form (sent when a new order is saved).
  int? accountId;
  String orderDate;
  String deliveryDate;
  String address;
  String status;
  String notes;
  List<OrderItem> items;

  // Internal creator information - not for customer documents.
  String createdByUserId;
  String createdByName;

  SalesOrder({
    required this.orderId,
    required this.customer,
    required this.branch,
    required this.orderDate,
    required this.deliveryDate,
    required this.address,
    required this.status,
    required this.notes,
    required this.items,
    this.createdByUserId = '',
    this.createdByName = '',
    this.accountId,
  });

  double get subtotal => items.fold(0, (sum, item) => sum + item.total);

  Map<String, dynamic> toJson() => {
    'orderId': orderId,
    'customer': customer,
    'branch': branch,
    'orderDate': orderDate,
    'deliveryDate': deliveryDate,
    'address': address,
    'status': status,
    'notes': notes,
    'items': items.map((e) => e.toJson()).toList(),
    'createdByUserId': createdByUserId,
    'createdByName': createdByName,
  };

  factory SalesOrder.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];

    return SalesOrder(
      orderId: json['orderId']?.toString() ?? '',
      customer: json['customer']?.toString() ?? '',
      branch: json['branch']?.toString() ?? '',
      orderDate: json['orderDate']?.toString() ?? '',
      deliveryDate: json['deliveryDate']?.toString() ?? '',
      address: json['address']?.toString() ?? '',
      status: json['status']?.toString() ?? 'New',
      notes: json['notes']?.toString() ?? '',
      createdByUserId: json['createdByUserId']?.toString() ?? '',
      createdByName: json['createdByName']?.toString() ?? '',
      items: rawItems is List
          ? rawItems
                .whereType<Map>()
                .map((e) => OrderItem.fromJson(Map<String, dynamic>.from(e)))
                .toList()
          : [],
    );
  }
}

// ==========================================
// SALES ORDERS SCREEN
// ==========================================

class SalesOrdersScreen extends StatefulWidget {
  final AppUser currentUser;

  const SalesOrdersScreen({super.key, required this.currentUser});

  @override
  State<SalesOrdersScreen> createState() => _SalesOrdersScreenState();
}

class _SalesOrdersScreenState extends State<SalesOrdersScreen> {
  static const Color teal = AppColors.primaryBlue;
  static const Color blue = AppColors.blue;
  static const Color green = AppColors.brandGreen;
  static const Color background = AppColors.background;

  List<SalesOrder> orders = [];
  bool loading = true;
  String search = '';

  @override
  void initState() {
    super.initState();
    loadOrders();
  }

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

  /// Loads the Sales Orders of the selected account from the backend.
  Future<void> loadOrders() async {
    try {
      final loaded = await SalesOrdersService.fetchAll();
      orders = loaded;
    } catch (e) {
      debugPrint('Sales Order Load Error: $e');
      _toast(_errorText(e, 'Unable to load Sales Orders.'));
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  // ==========================================
  // WHATSAPP AND EMAIL SHARING
  // ==========================================

  String buildSalesOrderMessage(SalesOrder order) {
    final buffer = StringBuffer();

    buffer.writeln('SALES ORDER');
    buffer.writeln('--------------------------');
    buffer.writeln('Order ID: ${order.orderId}');
    buffer.writeln('Customer: ${order.customer}');
    buffer.writeln('Account: ${order.branch}');
    buffer.writeln('Order Date: ${order.orderDate}');
    buffer.writeln('Delivery Date: ${order.deliveryDate}');
    buffer.writeln('Address: ${order.address}');
    buffer.writeln('Status: ${order.status}');
    buffer.writeln('');
    buffer.writeln('PRODUCT DETAILS');
    buffer.writeln('--------------------------');

    for (int i = 0; i < order.items.length; i++) {
      final item = order.items[i];

      buffer.writeln('${i + 1}. ${item.product}');
      buffer.writeln('   HSN/SAC: ${item.hsn}');
      buffer.writeln('   Quantity: ${item.quantity}');
      buffer.writeln('   Rate: Rs. ${item.rate.toStringAsFixed(2)}');
      buffer.writeln('   Amount: Rs. ${item.total.toStringAsFixed(2)}');
      buffer.writeln('');
    }

    buffer.writeln('Subtotal: Rs. ${order.subtotal.toStringAsFixed(2)}');

    if (order.notes.trim().isNotEmpty) {
      buffer.writeln('Notes: ${order.notes}');
    }

    return buffer.toString();
  }

  Future<void> shareSalesOrderWhatsApp(SalesOrder order) async {
    try {
      final uri = Uri.https('wa.me', '/', {
        'text': buildSalesOrderMessage(order),
      });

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
      debugPrint('WhatsApp Share Error: $e');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('WhatsApp sharing failed.')),
        );
      }
    }
  }

  Future<void> emailSalesOrder(SalesOrder order) async {
    try {
      final uri = Uri(
        scheme: 'mailto',
        queryParameters: {
          'subject': 'Sales Order ${order.orderId}',
          'body': buildSalesOrderMessage(order),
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
      debugPrint('Email Share Error: $e');

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Email sharing failed.')));
      }
    }
  }

  // ==========================================
  // OPEN FULL PAGE FORM
  // ==========================================

  Future<void> openOrderForm({SalesOrder? existing}) async {
    final result = await Navigator.push<SalesOrder>(
      context,
      MaterialPageRoute(
        builder: (_) => OrderForm(
          existing: existing,
          currentUser: widget.currentUser,
          orderNumber: existing?.orderId ?? 'Auto',
          onExport: (order, {required asPdf}) =>
              exportOrder(order, asPdf: asPdf),
          onPrint: (order) => exportOrder(order, asPdf: true, print: true),
        ),
      ),
    );

    if (result == null) return;

    result.id = existing?.id;

    try {
      final saved = await SalesOrdersService.save(result);
      await loadOrders();
      _toast('Sales Order ${saved.orderId} saved successfully!', ok: true);
    } catch (e) {
      debugPrint('Sales Order Save Error: $e');
      _toast(_errorText(e, 'Sales Order save failed. Please try again.'));
    }
  }

  // ==========================================
  // DELETE SALES ORDER
  // ==========================================

  Future<void> deleteOrder(SalesOrder order) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Sales Order?'),
        content: Text('Delete ${order.orderId}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await SalesOrdersService.delete(order);
      await loadOrders();
      _toast('Sales Order deleted.', ok: true);
    } catch (e) {
      debugPrint('Sales Order Delete Error: $e');
      _toast(_errorText(e, 'Delete failed. Try again.'));
    }
  }

  // ==========================================
  // SALES ORDER PDF / WORD EXPORT
  Future<void> exportOrder(
    SalesOrder order, {
    required bool asPdf,
    bool print = false,
  }) async {
    try {
      late final Uint8List bytes;

      if (asPdf) {
        // Generate PDF document.
        final pdfDocument = pw.Document();

        pdfDocument.addPage(
          pw.MultiPage(
            build: (context) => [
              pw.Center(
                child: pw.Text(
                  'VALARMATHI INDUSTRIES',
                  style: pw.TextStyle(
                    fontSize: 20,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.SizedBox(height: 8),
              pw.Center(
                child: pw.Text(
                  'SALES ORDER',
                  style: pw.TextStyle(
                    fontSize: 16,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.SizedBox(height: 20),
              pw.Text('Sales Order Number: ${order.orderId}'),
              pw.Text('Customer: ${order.customer}'),
              pw.Text('Account: ${order.branch}'),
              pw.Text('Order Date: ${order.orderDate}'),
              pw.Text('Delivery Date: ${order.deliveryDate}'),
              pw.Text('Delivery Address: ${order.address}'),
              pw.Text('Status: ${order.status}'),
              pw.SizedBox(height: 20),
              pw.Text(
                'PRODUCT DETAILS',
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              ),
              pw.SizedBox(height: 8),
              pw.Text('Product | HSN/SAC | Quantity | Rate | Amount'),
              pw.Divider(),
              ...order.items.map(
                (item) => pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 4),
                  child: pw.Text(
                    '${item.product} | ${item.hsn} | '
                    '${item.quantity} | '
                    'Rs. ${item.rate.toStringAsFixed(2)} | '
                    'Rs. ${item.total.toStringAsFixed(2)}',
                  ),
                ),
              ),
              pw.Divider(),
              pw.SizedBox(height: 12),
              pw.Text(
                'ORDER SUMMARY',
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              ),
              pw.Text('Subtotal: Rs. ${order.subtotal.toStringAsFixed(2)}'),
              pw.Text('Order Status: ${order.status}'),
              pw.Text('Notes: ${order.notes}'),
            ],
          ),
        );

        bytes = await pdfDocument.save();
      } else {
        // Generate Word DOCX document.
        final document = loadDocxDocument();

        document.addHeading(text: 'VALARMATHI INDUSTRIES', level: 1);
        document.addHeading(text: 'SALES ORDER', level: 2);

        void addLine(String label, String value) {
          document.addParagraph(text: '$label: $value');
        }

        addLine('Sales Order Number', order.orderId);
        addLine('Customer', order.customer);
        addLine('Account', order.branch);
        addLine('Order Date', order.orderDate);
        addLine('Delivery Date', order.deliveryDate);
        addLine('Delivery Address', order.address);
        addLine('Status', order.status);

        document.addHeading(text: 'PRODUCT DETAILS', level: 2);
        addLine('Columns', 'Product | HSN/SAC | Quantity | Rate | Amount');

        for (final item in order.items) {
          addLine(
            item.product,
            '${item.hsn} | ${item.quantity} | '
            'Rs. ${item.rate.toStringAsFixed(2)} | '
            'Rs. ${item.total.toStringAsFixed(2)}',
          );
        }

        document.addHeading(text: 'ORDER SUMMARY', level: 2);
        addLine('Subtotal', 'Rs. ${order.subtotal.toStringAsFixed(2)}');
        addLine('Order Status', order.status);
        addLine('Notes', order.notes);

        final builder = BytesBuilder();
        document.save(builder);
        bytes = builder.takeBytes();
      }
      if (print) {
        await Printing.layoutPdf(onLayout: (_) async => bytes);
        return;
      }

      final extension = asPdf ? 'pdf' : 'docx';
      final mimeType = asPdf
          ? 'application/pdf'
          : 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';

      final savedFile = await FilePicker.saveFile(
        dialogTitle: 'Save ${order.orderId}',
        fileName: '${order.orderId}.$extension',
        bytes: bytes,
        mimeType: mimeType,
      );

      if (!mounted) return;

      if (savedFile != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${order.orderId}.$extension saved successfully.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e, stackTrace) {
      debugPrint('Sales Order export error: $e');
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

  double get totalValue => orders.fold(0, (sum, e) => sum + e.subtotal);

  List<SalesOrder> get filteredOrders {
    return orders.where((e) {
      return e.orderId.toLowerCase().contains(search.toLowerCase()) ||
          e.customer.toLowerCase().contains(search.toLowerCase());
    }).toList();
  }

  String money(double value) => '\u20B9${value.toStringAsFixed(2)}';

  Color statusColor(String value) {
    switch (value) {
      case 'New':
        return const Color(0xFF078BD0);
      case 'Confirmed':
        return const Color(0xFF00A85A);
      case 'Production':
        return const Color(0xFF8B5CF6);
      case 'Quality Check':
        return const Color(0xFFF59E0B);
      case 'Ready for Delivery':
        return const Color(0xFF0891B2);
      case 'Delivered':
        return const Color(0xFF15803D);
      case 'Cancelled':
        return const Color(0xFFDC2626);
      default:
        return Colors.blueGrey;
    }
  }

  // ==========================================
  // RESPONSIVE MAIN SCREEN
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 600;
        final pagePadding = isMobile ? 16.0 : 24.0;
        final statWidth = isMobile
            ? constraints.maxWidth - (pagePadding * 2)
            : 210.0;

        return Scaffold(
          backgroundColor: background,
          body: loading
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                  padding: EdgeInsets.all(pagePadding),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (isMobile) ...[
                        const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Sales Orders',
                              style: TextStyle(
                                fontSize: 25,
                                fontWeight: FontWeight.bold,
                                color: AppColors.deepBlue,
                              ),
                            ),
                            SizedBox(height: 5),
                            Text('Create and manage customer orders'),
                          ],
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () => openOrderForm(),
                            icon: const Icon(Icons.add),
                            label: const Text('Create Order'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: blue,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 15),
                            ),
                          ),
                        ),
                      ] else
                        Row(
                          children: [
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Sales Orders',
                                    style: TextStyle(
                                      fontSize: 27,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.deepBlue,
                                    ),
                                  ),
                                  SizedBox(height: 5),
                                  Text('Create and manage customer orders'),
                                ],
                              ),
                            ),
                            ElevatedButton.icon(
                              onPressed: () => openOrderForm(),
                              icon: const Icon(Icons.add),
                              label: const Text('Create Order'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: blue,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.all(16),
                              ),
                            ),
                          ],
                        ),
                      const SizedBox(height: 24),
                      Wrap(
                        spacing: 16,
                        runSpacing: 16,
                        children: [
                          statCard(
                            'Total Orders',
                            orders.length.toString(),
                            Icons.shopping_bag_outlined,
                            blue,
                            width: statWidth,
                          ),
                          statCard(
                            'Order Value',
                            money(totalValue),
                            Icons.currency_rupee,
                            green,
                            width: statWidth,
                          ),
                          statCard(
                            'Active Orders',
                            orders
                                .where(
                                  (e) =>
                                      e.status != 'Delivered' &&
                                      e.status != 'Cancelled',
                                )
                                .length
                                .toString(),
                            Icons.pending_actions,
                            Colors.orange,
                            width: statWidth,
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      TextField(
                        decoration: InputDecoration(
                          hintText: 'Search Order Number / Customer',
                          prefixIcon: const Icon(Icons.search),
                          filled: true,
                          fillColor: Colors.white,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 16,
                            horizontal: 14,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        onChanged: (value) {
                          setState(() => search = value);
                        },
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Order List',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppColors.deepBlue,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (filteredOrders.isEmpty)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(35),
                            child: Text('No Sales Orders Found'),
                          ),
                        ),
                      ...filteredOrders.map((order) => orderCard(order)),
                    ],
                  ),
                ),
        );
      },
    );
  }

  Widget statCard(
    String title,
    String value,
    IconData icon,
    Color color, {
    required double width,
  }) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFDCE4EA)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 12)),
                const SizedBox(height: 5),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget orderCard(SalesOrder order) {
    final color = statusColor(order.status);

    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    order.orderId,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 17,
                      color: teal,
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'edit') {
                      openOrderForm(existing: order);
                    } else if (value == 'whatsapp') {
                      shareSalesOrderWhatsApp(order);
                    } else if (value == 'email') {
                      emailSalesOrder(order);
                    } else if (value == 'delete') {
                      deleteOrder(order);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit')),
                    PopupMenuItem(
                      value: 'whatsapp',
                      child: Row(
                        children: [
                          Icon(Icons.chat, color: Colors.green),
                          SizedBox(width: 10),
                          Text('WhatsApp'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'email',
                      child: Row(
                        children: [
                          Icon(Icons.email_outlined, color: Colors.blue),
                          SizedBox(width: 10),
                          Text('Email'),
                        ],
                      ),
                    ),
                    PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
              ],
            ),
            const Divider(),

            if (widget.currentUser.isOwner && order.createdByName.isNotEmpty)
              detailRow('Created By', order.createdByName),

            detailRow('Customer', order.customer),
            detailRow('Account', order.branch),
            detailRow('Order Date', order.orderDate),
            detailRow('Delivery Date', order.deliveryDate),
            detailRow('Products', order.items.length.toString()),
            detailRow('Order Amount', money(order.subtotal)),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Status',
                      style: TextStyle(color: Colors.black54),
                    ),
                  ),
                  Flexible(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          order.status,
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => openOrderForm(existing: order),
                icon: const Icon(Icons.edit),
                label: const Text('Edit Order'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: const TextStyle(color: Colors.black54)),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

// ==========================================
// SALES ORDER CREATE / EDIT FULL PAGE
// ==========================================

class OrderForm extends StatefulWidget {
  final SalesOrder? existing;
  final AppUser currentUser;
  final String orderNumber;
  final Future<void> Function(SalesOrder order, {required bool asPdf}) onExport;
  final Future<void> Function(SalesOrder order) onPrint;

  const OrderForm({
    super.key,
    this.existing,
    required this.currentUser,
    required this.orderNumber,
    required this.onExport,
    required this.onPrint,
  });

  @override
  State<OrderForm> createState() => _OrderFormState();
}

class _OrderFormState extends State<OrderForm> {
  final formKey = GlobalKey<FormState>();

  late TextEditingController customer;
  late TextEditingController orderDate;
  late TextEditingController deliveryDate;
  late TextEditingController address;
  late TextEditingController notes;

  String branch = '';
  String status = 'New';

  final List<_ItemDraft> items = [];

  /// The business accounts this user may use (Valarmathi Industries, Sri Valarmathi ...).
  List<String> get branches =>
      widget.currentUser.accounts.map((a) => a.name).toList();

  int? _accountIdOf(String name) {
    for (final a in widget.currentUser.accounts) {
      if (a.name == name) return a.id;
    }
    return null;
  }

  final statuses = [
    'New',
    'Confirmed',
    'Production',
    'Quality Check',
    'Ready for Delivery',
    'Delivered',
    'Cancelled',
  ];

  @override
  void initState() {
    super.initState();

    final old = widget.existing;

    customer = TextEditingController(text: old?.customer ?? '');
    orderDate = TextEditingController(text: old?.orderDate ?? _today());
    deliveryDate = TextEditingController(text: old?.deliveryDate ?? '');
    address = TextEditingController(text: old?.address ?? '');
    notes = TextEditingController(text: old?.notes ?? '');

    // The Sales Order has no account field: it is kept under the account selected
    // at the top (the account is chosen on the Quotation / Invoice instead).
    String selectedName = '';
    final scopeId = int.tryParse(ApiClient.instance.accountScope ?? '');
    for (final a in widget.currentUser.accounts) {
      if (a.id == scopeId) selectedName = a.name;
    }
    branch = branches.contains(old?.branch)
        ? old!.branch
        : (selectedName.isNotEmpty
            ? selectedName
            : (branches.isNotEmpty ? branches.first : ''));
    status = statuses.contains(old?.status) ? old!.status : 'New';

    if (old != null) {
      for (final item in old.items) {
        items.add(_ItemDraft.fromItem(item));
      }
    } else {
      items.add(_ItemDraft());
    }

    for (final item in items) {
      item.qty.addListener(_refresh);
      item.rate.addListener(_refresh);
    }
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  String _today() {
    final now = DateTime.now();

    return '${now.day.toString().padLeft(2, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.year}';
  }

  double get subtotal {
    return items.fold(0, (sum, item) {
      final qty = int.tryParse(item.qty.text) ?? 0;
      final rate = double.tryParse(item.rate.text) ?? 0;
      return sum + qty * rate;
    });
  }

  void addItem() {
    final item = _ItemDraft();

    item.qty.addListener(_refresh);
    item.rate.addListener(_refresh);

    setState(() => items.add(item));
  }

  /// Products loaded from the backend Products module.
  List<ProductPrice> catalog = [];

  bool _catalogRequested = false;
  bool _catalogLoading = false;
  String? _catalogError;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (_catalogRequested) return;

    _catalogRequested = true;
    _reloadCatalog();
  }

  /// Loads products and exposes errors instead of silently hiding them.
  Future<void> _reloadCatalog() async {
    if (!mounted) return;

    setState(() {
      _catalogLoading = true;
      _catalogError = null;
    });

    try {
      final loadedProducts = await LookupsService.catalog();

      if (!mounted) return;

      setState(() {
        catalog = loadedProducts;
        _catalogLoading = false;
        _catalogError = loadedProducts.isEmpty
            ? 'No products are available for the selected business account.'
            : null;
      });
    } catch (error, stackTrace) {
      debugPrint('Sales Order product loading error: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      setState(() {
        _catalogLoading = false;
        _catalogError = error is ApiException
            ? error.message
            : 'Unable to load products. Please check the backend connection.';
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_catalogError!),
          backgroundColor: Colors.red,
          action: SnackBarAction(
            label: 'Retry',
            textColor: Colors.white,
            onPressed: _reloadCatalog,
          ),
        ),
      );
    }
  }

  void removeItem(int index) {
    if (items.length <= 1) return;

    setState(() {
      final removed = items.removeAt(index);
      removed.dispose();
    });
  }

  SalesOrder? buildOrderFromForm() {
    if (!formKey.currentState!.validate()) return null;
    final orderItems = items.map((e) {
      return OrderItem(
        product: e.product.text.trim(),
        hsn: e.hsn.text.trim(),
        quantity: int.parse(e.qty.text),
        rate: double.parse(e.rate.text),
      );
    }).toList();
    return SalesOrder(
      orderId: widget.orderNumber,
      customer: customer.text.trim(),
      branch: branch,
      accountId: _accountIdOf(branch),
      orderDate: orderDate.text.trim(),
      deliveryDate: deliveryDate.text.trim(),
      address: address.text.trim(),
      status: status,
      notes: notes.text.trim(),
      items: orderItems,

      // New order: capture logged-in user.
      // Edit order: preserve the original creator.
      createdByUserId: widget.existing?.createdByUserId.isNotEmpty == true
          ? widget.existing!.createdByUserId
          : widget.currentUser.id,
      createdByName: widget.existing?.createdByName.isNotEmpty == true
          ? widget.existing!.createdByName
          : widget.currentUser.fullName,
    );
  }

  Future<void> exportCurrentOrder({required bool asPdf}) async {
    final order = buildOrderFromForm();
    if (order == null) return;
    await widget.onExport(order, asPdf: asPdf);
  }

  Future<void> printCurrentOrder() async {
    final order = buildOrderFromForm();
    if (order == null) return;
    await widget.onPrint(order);
  }

  void saveOrder() {
    final result = buildOrderFromForm();
    if (result == null) return;
    Navigator.pop(context, result);
  }

  @override
  void dispose() {
    customer.dispose();
    orderDate.dispose();
    deliveryDate.dispose();
    address.dispose();
    notes.dispose();

    for (final item in items) {
      item.dispose();
    }

    super.dispose();
  }

  // ==========================================
  // RESPONSIVE FORM SCREEN
  // ==========================================

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existing != null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 600;
        final formPadding = isMobile ? 12.0 : 18.0;

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            backgroundColor: AppColors.primaryBlue,
            foregroundColor: AppColors.textPrimary,
            elevation: 0,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isEditing ? 'Edit Sales Order' : 'Create Sales Order',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'Order No: ${widget.orderNumber}',
                  style: const TextStyle(fontSize: 12, color: Colors.white70),
                ),
              ],
            ),
          ),
          body: SafeArea(
            child: Form(
              key: formKey,
              child: Column(
                children: [
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 900),
                        child: SingleChildScrollView(
                          padding: EdgeInsets.all(formPadding),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _sectionCard(
                                title: 'Customer Information',
                                subtitle: 'Enter customer and delivery details',
                                icon: Icons.business_outlined,
                                isMobile: isMobile,
                                child: Column(
                                  children: [
                                    // Logged-in user - internal creator information
                                    if (widget.existing == null ||
                                        widget.currentUser.isOwner)
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(12),
                                        margin: const EdgeInsets.only(
                                          bottom: 12,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.primaryBlue
                                              .withOpacity(0.08),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          border: Border.all(
                                            color: AppColors.primaryBlue
                                                .withOpacity(0.35),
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
                                                    ? widget
                                                          .existing!
                                                          .createdByName
                                                    : widget
                                                          .currentUser
                                                          .fullName,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    field('Customer / Company Name', customer),
                                    if (isMobile) ...[
                                      field('Order Date', orderDate),
                                      field(
                                        'Delivery Date',
                                        deliveryDate,
                                        requiredField: false,
                                      ),
                                    ] else
                                      Row(
                                        children: [
                                          Expanded(
                                            child: field(
                                              'Order Date',
                                              orderDate,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: field(
                                              'Delivery Date',
                                              deliveryDate,
                                              requiredField: false,
                                            ),
                                          ),
                                        ],
                                      ),
                                    field(
                                      'Delivery Address',
                                      address,
                                      maxLines: 3,
                                    ),
                                    field(
                                      'Notes',
                                      notes,
                                      requiredField: false,
                                      maxLines: 3,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              _sectionCard(
                                title: 'Product Details',
                                subtitle:
                                    'Add products and enter quantity and rate',
                                icon: Icons.inventory_2_outlined,
                                isMobile: isMobile,
                                trailing: OutlinedButton.icon(
                                  onPressed: addItem,
                                  icon: const Icon(Icons.add, size: 18),
                                  label: const Text('Add Product'),
                                ),
                                child: Column(
                                  children: [
                                    ...items.asMap().entries.map((entry) {
                                      final index = entry.key;
                                      final item = entry.value;

                                      return Container(
                                        margin: const EdgeInsets.only(
                                          bottom: 14,
                                        ),
                                        padding: const EdgeInsets.all(14),
                                        decoration: BoxDecoration(
                                          color: AppColors.background,
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                          border: Border.all(
                                            color: Colors.grey.shade300,
                                          ),
                                        ),
                                        child: Column(
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    'Product ${index + 1}',
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 15,
                                                    ),
                                                  ),
                                                ),
                                                if (items.length > 1)
                                                  IconButton(
                                                    tooltip: 'Remove product',
                                                    onPressed: () =>
                                                        removeItem(index),
                                                    icon: const Icon(
                                                      Icons.delete_outline,
                                                      color: Colors.red,
                                                    ),
                                                  ),
                                              ],
                                            ),
                                            _ProductPicker(
                                              catalog: catalog,
                                              onReload: _reloadCatalog,
                                              initialCode: item.code.text,
                                              initialName: item.product.text,
                                              onPicked: (p) => setState(() {
                                                item.code.text = p.code;
                                                item.product.text = p.name;
                                                item.hsn.text = p.hsnCode;
                                                // Sales Orders use the product selling price.
                                                item.rate.text =
                                                    p.quotationPrice.toStringAsFixed(2);
                                              }),
                                            ),
                                            const SizedBox(height: 12),
                                            field(
                                              'Product Description',
                                              item.product,
                                            ),
                                            field(
                                              'HSN / SAC Code',
                                              item.hsn,
                                              requiredField: false,
                                            ),
                                            if (isMobile) ...[
                                              field(
                                                'Quantity',
                                                item.qty,
                                                number: true,
                                              ),
                                              field(
                                                'Rate (\u20B9)',
                                                item.rate,
                                                number: true,
                                              ),
                                            ] else
                                              Row(
                                                children: [
                                                  Expanded(
                                                    child: field(
                                                      'Quantity',
                                                      item.qty,
                                                      number: true,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 12),
                                                  Expanded(
                                                    child: field(
                                                      'Rate (\u20B9)',
                                                      item.rate,
                                                      number: true,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            const SizedBox(height: 6),
                                            Align(
                                              alignment: Alignment.centerRight,
                                              child: Text(
                                                'Amount: \u20B9${item.amount.toStringAsFixed(2)}',
                                                style: TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.bold,
                                                  color: const Color(
                                                    0xFF004C4B,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    }),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              _sectionCard(
                                title: 'Order Summary',
                                subtitle:
                                    'Review order status and total amount',
                                icon: Icons.receipt_long_outlined,
                                isMobile: isMobile,
                                child: Column(
                                  children: [
                                    _dropdownField(
                                      label: 'Order Status',
                                      value: status,
                                      options: statuses,
                                      onChanged: (value) {
                                        setState(() => status = value);
                                      },
                                    ),
                                    const SizedBox(height: 18),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(18),
                                      decoration: BoxDecoration(
                                        color: AppColors.background,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: isMobile
                                          ? Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                const Text(
                                                  'Order Subtotal',
                                                  style: TextStyle(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                                const SizedBox(height: 8),
                                                Text(
                                                  '\u20B9${subtotal.toStringAsFixed(2)}',
                                                  style: TextStyle(
                                                    fontSize: 21,
                                                    fontWeight: FontWeight.bold,
                                                    color: const Color(
                                                      0xFF004C4B,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            )
                                          : Row(
                                              children: [
                                                const Expanded(
                                                  child: Text(
                                                    'Order Subtotal',
                                                    style: TextStyle(
                                                      fontSize: 16,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                                Text(
                                                  '\u20B9${subtotal.toStringAsFixed(2)}',
                                                  style: TextStyle(
                                                    fontSize: 21,
                                                    fontWeight: FontWeight.bold,
                                                    color: const Color(
                                                      0xFF004C4B,
                                                    ),
                                                  ),
                                                ),
                                              ],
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
                    ),
                  ),

                  // BOTTOM SAVE / CANCEL BUTTONS
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(
                      horizontal: formPadding,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.06),
                          blurRadius: 10,
                          offset: const Offset(0, -3),
                        ),
                      ],
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 900),
                        child: isMobile
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: () =>
                                        exportCurrentOrder(asPdf: true),
                                    icon: const Icon(Icons.picture_as_pdf),
                                    label: const Text('PDF'),
                                  ),
                                  const SizedBox(height: 6),
                                  OutlinedButton.icon(
                                    onPressed: () =>
                                        exportCurrentOrder(asPdf: false),
                                    icon: const Icon(
                                      Icons.description_outlined,
                                    ),
                                    label: const Text('Word'),
                                  ),
                                  const SizedBox(height: 6),
                                  OutlinedButton.icon(
                                    onPressed: printCurrentOrder,
                                    icon: const Icon(Icons.print_outlined),
                                    label: const Text('Print'),
                                  ),
                                  const SizedBox(height: 8),
                                  ElevatedButton.icon(
                                    onPressed: saveOrder,
                                    icon: const Icon(Icons.save_outlined),
                                    label: Text(
                                      isEditing ? 'Update Order' : 'Save Order',
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.primaryBlue,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 8,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  OutlinedButton(
                                    onPressed: () => Navigator.pop(context),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppColors.primaryBlue,
                                      side: const BorderSide(
                                        color: AppColors.primaryBlue,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 8,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                    child: const Text('Cancel'),
                                  ),
                                ],
                              )
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: () =>
                                        exportCurrentOrder(asPdf: true),
                                    icon: const Icon(Icons.picture_as_pdf),
                                    label: const Text('PDF'),
                                  ),
                                  const SizedBox(width: 8),
                                  OutlinedButton.icon(
                                    onPressed: () =>
                                        exportCurrentOrder(asPdf: false),
                                    icon: const Icon(
                                      Icons.description_outlined,
                                    ),
                                    label: const Text('Word'),
                                  ),
                                  const SizedBox(width: 8),
                                  OutlinedButton.icon(
                                    onPressed: printCurrentOrder,
                                    icon: const Icon(Icons.print_outlined),
                                    label: const Text('Print'),
                                  ),
                                  const SizedBox(width: 12),
                                  SizedBox(
                                    width: 180,
                                    child: OutlinedButton(
                                      onPressed: () => Navigator.pop(context),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppColors.primaryBlue,
                                        side: const BorderSide(
                                          color: AppColors.primaryBlue,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 8,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                      ),
                                      child: const Text('Cancel'),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  SizedBox(
                                    width: 180,
                                    child: ElevatedButton.icon(
                                      onPressed: saveOrder,
                                      icon: const Icon(Icons.save_outlined),
                                      label: Text(
                                        isEditing
                                            ? 'Update Order'
                                            : 'Save Order',
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.primaryBlue,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 8,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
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
          ),
        );
      },
    );
  }

  // ==========================================
  // SECTION CARD
  // ==========================================

  Widget _sectionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Widget child,
    required bool isMobile,
    Widget? trailing,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: AppColors.primaryBlue),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null && !isMobile) trailing,
            ],
          ),
          if (trailing != null && isMobile) ...[
            const SizedBox(height: 12),
            SizedBox(width: double.infinity, child: trailing),
          ],
          const SizedBox(height: 20),
          child,
        ],
      ),
    );
  }

  // ==========================================
  // DROPDOWN FIELD
  // ==========================================

  Widget _dropdownField({
    required String label,
    required String value,
    required List<String> options,
    required ValueChanged<String> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 15,
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(11)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: BorderSide(color: AppColors.primaryBlue, width: 1.5),
        ),
      ),
      items: options.map((option) {
        return DropdownMenuItem(value: option, child: Text(option));
      }).toList(),
      onChanged: (newValue) {
        if (newValue != null) onChanged(newValue);
      },
    );
  }

  // ==========================================
  // TEXT FORM FIELD
  // ==========================================

  Widget field(
    String label,
    TextEditingController controller, {
    bool number = false,
    bool requiredField = true,
    int maxLines = 1,
  }) {
    final isDateField = label == 'Order Date' || label == 'Delivery Date';

    Future<void> pickDate() async {
      final parts = controller.text.split('-');

      DateTime initialDate = DateTime.now();

      if (parts.length == 3) {
        final day = int.tryParse(parts[0]);
        final month = int.tryParse(parts[1]);
        final year = int.tryParse(parts[2]);

        if (day != null && month != null && year != null) {
          final parsedDate = DateTime.tryParse(
            '${year.toString().padLeft(4, '0')}-'
            '${month.toString().padLeft(2, '0')}-'
            '${day.toString().padLeft(2, '0')}',
          );

          if (parsedDate != null) {
            initialDate = parsedDate;
          }
        }
      }

      final pickedDate = await showDatePicker(
        context: context,
        initialDate: initialDate,
        firstDate: DateTime(2000),
        lastDate: DateTime(2100),

        builder: (context, child) {
          return Theme(
            data: Theme.of(context).copyWith(
              colorScheme: const ColorScheme.light(
                primary: Color(0xFF0757A6),
                onPrimary: Colors.white,
                surface: Colors.white,
                onSurface: Color(0xFF172033),
              ),
              datePickerTheme: const DatePickerThemeData(
                headerHeadlineStyle: TextStyle(fontSize: 20),
                headerHelpStyle: TextStyle(fontSize: 11),
                weekdayStyle: TextStyle(fontSize: 11),
                dayStyle: TextStyle(fontSize: 12),
                yearStyle: TextStyle(fontSize: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.all(Radius.circular(12)),
                ),
              ),
            ),
            child: MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(0.85)),
              child: child!,
            ),
          );
        },
      );

      if (pickedDate != null) {
        controller.text =
            '${pickedDate.day.toString().padLeft(2, '0')}-'
            '${pickedDate.month.toString().padLeft(2, '0')}-'
            '${pickedDate.year}';
      }
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        readOnly: isDateField,
        onTap: isDateField ? pickDate : null,
        keyboardType: number
            ? const TextInputType.numberWithOptions(decimal: true)
            : maxLines > 1
            ? TextInputType.multiline
            : TextInputType.text,
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: Colors.white,
          suffixIcon: isDateField
              ? IconButton(
                  onPressed: pickDate,
                  icon: const Icon(
                    Icons.calendar_month_outlined,
                    color: Color(0xFF0757A6),
                  ),
                )
              : null,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 15,
          ),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(11)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(11),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(11),
            borderSide: const BorderSide(color: Color(0xFF0757A6), width: 1.5),
          ),
        ),
        validator: (value) {
          if (requiredField && (value == null || value.trim().isEmpty)) {
            return 'Please enter $label';
          }

          if (number && requiredField) {
            final parsed = double.tryParse(value ?? '');

            if (parsed == null || parsed <= 0) {
              return 'Enter a valid positive number';
            }

            if (label == 'Quantity' && parsed != parsed.roundToDouble()) {
              return 'Quantity must be a whole number';
            }
          }

          return null;
        },
      ),
    );
  }
}

// ==========================================
// PRODUCT DRAFT
// ==========================================

class _ItemDraft {
  final code = TextEditingController();
  final product = TextEditingController();
  final hsn = TextEditingController();
  final qty = TextEditingController(text: '1');
  final rate = TextEditingController(text: '0');

  _ItemDraft();

  factory _ItemDraft.fromItem(OrderItem item) {
    return _ItemDraft()
      ..product.text = item.product
      ..hsn.text = item.hsn
      ..qty.text = item.quantity.toString()
      ..rate.text = item.rate.toString();
  }

  double get amount {
    return (int.tryParse(qty.text) ?? 0) * (double.tryParse(rate.text) ?? 0);
  }

  void dispose() {
    code.dispose();
    product.dispose();
    hsn.dispose();
    qty.dispose();
    rate.dispose();
  }
}


/// Category -> Product drop-downs. Picking a product fills its name, HSN and
/// Quotation Amount in the Sales Order line.
class _ProductPicker extends StatefulWidget {
  final List<ProductPrice> catalog;
  final ValueChanged<ProductPrice> onPicked;
  final bool loading;
  final String? error;
  final VoidCallback onReload;

  /// Saved product of this line: the drop-downs open with it already selected.
  final String initialCode;
  final String initialName;

  const _ProductPicker({
    required this.catalog,
    required this.onPicked,
    required this.onReload,
    this.loading = false,
    this.error,
    this.initialCode = '',
    this.initialName = '',
  });

  @override
  State<_ProductPicker> createState() => _ProductPickerState();
}

class _ProductPickerState extends State<_ProductPicker> {
  String category = '';
  String? code;
  ProductPrice? picked;
  bool _restored = false;

  @override
  Widget build(BuildContext context) {
    if (!_restored && widget.catalog.isNotEmpty) {
      _restored = true;
      final c = widget.initialCode.trim().toLowerCase();
      final n = widget.initialName.trim().toLowerCase();
      for (final p in widget.catalog) {
        if ((c.isNotEmpty && p.code.toLowerCase() == c) ||
            (c.isEmpty && n.isNotEmpty && p.name.toLowerCase() == n)) {
          category = p.category.trim().isEmpty
              ? 'Uncategorised'
              : p.category.trim();
          code = p.code;
          picked = p;
          break;
        }
      }
    }
    final categories = widget.catalog
        .map((p) => p.category.trim().isEmpty ? 'Uncategorised' : p.category.trim())
        .toSet()
        .toList()
      ..sort();

    final products = widget.catalog.where((p) {
      final productCategory =
          p.category.trim().isEmpty ? 'Uncategorised' : p.category.trim();
      return category.isEmpty || productCategory == category;
    }).toList();
    final decoration = InputDecoration(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(11)),
    );

    final categoryField = DropdownButtonFormField<String>(
      key: ValueKey('cat_$category'),
      initialValue: category.isEmpty ? null : category,
      isExpanded: true,
      decoration: decoration.copyWith(labelText: 'Category'),
      hint: Text(
        widget.catalog.isEmpty ? 'No products yet' : 'All categories',
      ),
      items: [
        for (final c in categories) DropdownMenuItem(value: c, child: Text(c)),
      ],
      onChanged: (v) => setState(() {
        category = v ?? '';
        code = null;
      }),
    );

    final productField = DropdownButtonFormField<String>(
      key: ValueKey('prod_${category}_$code'),
      initialValue: products.any((p) => p.code == code) ? code : null,
      isExpanded: true,
      decoration: decoration.copyWith(labelText: 'Product ID'),
      hint: const Text('Select product'),
      items: [
        for (final p in products)
          DropdownMenuItem(
            value: p.code,
            child: Text('${p.code} - ${p.name}', overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (v) {
        if (v == null) return;
        final picked = products.firstWhere((p) => p.code == v);
        setState(() {
          code = v;
          this.picked = picked;
        });
        widget.onPicked(picked);
      },
    );

    return LayoutBuilder(
      builder: (context, c) {
        if (widget.catalog.isEmpty) {
          if (widget.loading) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Row(
                children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 10),
                  Text('Loading products...'),
                ],
              ),
            );
          }

          return Align(
            alignment: Alignment.centerLeft,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.error ?? 'No products found.',
                  style: TextStyle(
                    color: widget.error == null
                        ? Colors.black54
                        : Colors.red.shade700,
                  ),
                ),
                const SizedBox(height: 6),
                TextButton.icon(
                  onPressed: widget.onReload,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Retry loading products'),
                ),
              ],
            ),
          );
        }
        final info = picked == null
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Product cost: ₹${picked!.invoicePrice.toStringAsFixed(2)}   |   Selling price: ₹${picked!.quotationPrice.toStringAsFixed(2)}',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
              );
        if (c.maxWidth < 520) {
          return Column(
            children: [
              categoryField,
              const SizedBox(height: 12),
              productField,
              info,
            ],
          );
        }
        return Column(
          children: [
            Row(
              children: [
                Expanded(child: categoryField),
                const SizedBox(width: 12),
                Expanded(flex: 2, child: productField),
              ],
            ),
            info,
          ],
        );
      },
    );
  }
}
