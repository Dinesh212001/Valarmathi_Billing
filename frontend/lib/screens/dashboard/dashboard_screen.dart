
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../services/dashboard_service.dart';

// =====================================================
// DASHBOARD CONTENT
// =====================================================

class DashboardContent extends StatefulWidget {
  final void Function(int)? onNavigate;

  const DashboardContent({super.key, this.onNavigate});

  @override
  State<DashboardContent> createState() => _DashboardContentState();
}

class _DashboardContentState extends State<DashboardContent> {
  bool isLoading = false;
  String? errorMessage;

  Map<String, dynamic> summary = {};
  Map<String, dynamic> pendingPaymentsData = {};
  List<dynamic> recentOrders = [];
  List<dynamic> lowStockProducts = [];
  List<dynamic> salesTrend = [];

  // Recent documents grouped by module, including the user who created them.
  List<dynamic> salesOrderBillingPersons = [];
  List<dynamic> invoiceBillingPersons = [];
  List<dynamic> quotationBillingPersons = [];

  @override
  void initState() {
    super.initState();
    loadDashboard();
  }

  // Fetch all dashboard figures and lists from the authenticated Node.js API.
  Future<void> loadDashboard() async {
    if (mounted) {
      setState(() {
        isLoading = true;
        errorMessage = null;
      });
    }

    try {
      final data = await DashboardService.fetchDashboard();
      if (!mounted) return;

      final apiSummary = data['summary'];
      final apiPending = data['pendingPayments'];
      setState(() {
        summary = apiSummary is Map
            ? Map<String, dynamic>.from(apiSummary)
            : <String, dynamic>{};
        pendingPaymentsData = apiPending is Map
            ? Map<String, dynamic>.from(apiPending)
            : <String, dynamic>{'payments': <dynamic>[], 'total_pending': 0, 'count': 0};
        recentOrders = data['recentOrders'] is List
            ? List<dynamic>.from(data['recentOrders'])
            : <dynamic>[];
        lowStockProducts = data['lowStockProducts'] is List
            ? List<dynamic>.from(data['lowStockProducts'])
            : <dynamic>[];
        salesTrend = data['salesTrend'] is List
            ? List<dynamic>.from(data['salesTrend'])
            : <dynamic>[];
        salesOrderBillingPersons = data['salesOrderBillingPersons'] is List
            ? List<dynamic>.from(data['salesOrderBillingPersons'])
            : <dynamic>[];
        invoiceBillingPersons = data['invoiceBillingPersons'] is List
            ? List<dynamic>.from(data['invoiceBillingPersons'])
            : <dynamic>[];
        quotationBillingPersons = data['quotationBillingPersons'] is List
            ? List<dynamic>.from(data['quotationBillingPersons'])
            : <dynamic>[];
        isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        isLoading = false;
        errorMessage = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  dynamic getValue(List<String> keys, {dynamic fallback = 0}) {
    for (final key in keys) {
      if (summary.containsKey(key) && summary[key] != null) {
        return summary[key];
      }
    }
    return fallback;
  }

  String formatAmount(dynamic amount) {
    final value = double.tryParse(amount.toString()) ?? 0;

    return '\u{20B9}${value.toStringAsFixed(2)}';
  }

  String formatNumber(dynamic value) {
    if (value == null) return '0';
    return value.toString();
  }

  List<dynamic> get pendingPayments {
    final data = pendingPaymentsData['payments'];

    if (data is List) {
      return data;
    }

    return [];
  }

  dynamic get pendingPaymentTotal {
    return pendingPaymentsData['total_pending'] ??
        pendingPaymentsData['totalPending'] ??
        getValue(['outstanding', 'outstanding_amount', 'total_outstanding']);
  }

  dynamic get pendingPaymentCount {
    return pendingPaymentsData['count'] ??
        pendingPaymentsData['pending_count'] ??
        pendingPayments.length;
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // PAGE TITLE
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Dashboard',
                      style: TextStyle(
                        fontSize: 27,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 5),
                    Text(
                      'Overview of your business performance',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Refresh Dashboard',
                onPressed: loadDashboard,
                icon: const Icon(Icons.refresh),
              ),
              ElevatedButton.icon(
                onPressed: () => widget.onNavigate?.call(6),
                icon: const Icon(Icons.add),
                label: const Text('Create Invoice'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.woodBrown,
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

          const SizedBox(height: 20),

          // FURNITURE HERO BANNER
          _FurnitureDashboardBanner(
            onCreateInvoice: () => widget.onNavigate?.call(6),
          ),

          const SizedBox(height: 22),

          // LOADING
          if (isLoading)
            const Padding(
              padding: EdgeInsets.all(30),
              child: Center(
                child: CircularProgressIndicator(),
              ),
            ),

          // ERROR
          if (errorMessage != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.red.withOpacity(0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Unable to load Dashboard data',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.red,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(errorMessage!),
                  const SizedBox(height: 10),
                  ElevatedButton(
                    onPressed: loadDashboard,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),

          // STATISTICS
          LayoutBuilder(
            builder: (context, constraints) {
              int columns = 4;

              if (constraints.maxWidth < 800) {
                columns = 2;
              }

              if (constraints.maxWidth < 600) {
                columns = 1;
              }

              return GridView.count(
                crossAxisCount: columns,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio: columns == 4 ? 2.20 : columns == 2 ? 1.90 : 2.20,
                children: [
                  StatCard(
                    title: 'Total Sales',
                    value: formatAmount(
                      getValue(['total_sales', 'totalSales', 'sales']),
                    ),
                    subtitle: 'From invoices',
                    icon: Icons.currency_rupee,
                    color: AppColors.success,
                  ),
                  StatCard(
                    title: 'Active Orders',
                    value: formatNumber(
                      getValue(['active_orders', 'activeOrders', 'orders']),
                    ),
                    subtitle: 'Orders in progress',
                    icon: Icons.shopping_bag_outlined,
                    color: const Color(0xFF0759A5),
                  ),
                  StatCard(
                    title: 'Outstanding',
                    value: formatAmount(pendingPaymentTotal),
                    subtitle: '$pendingPaymentCount pending payments',
                    icon: Icons.account_balance_wallet_outlined,
                    color: AppColors.warning,
                  ),
                  StatCard(
                    title: 'Products',
                    value: formatNumber(
                      getValue(['total_products', 'totalProducts', 'products']),
                    ),
                    subtitle: '${lowStockProducts.length} low stock items',
                    icon: Icons.chair_outlined,
                    color: AppColors.caramel,
                  ),
                ],
              );
            },
          ),

          const SizedBox(height: 20),

          // BUSINESS PULSE
          BusinessPulse(
            onNavigate: widget.onNavigate,
            overdueCount: pendingPayments.length,
            lowStockCount: lowStockProducts.length,
            activeOrders: getValue(['active_orders', 'activeOrders']),
          ),

          const SizedBox(height: 18),

          // SALES TREND: DAILY ISSUED INVOICE TOTALS FROM THE BACKEND
          SalesTrendCard(orders: salesTrend),

          const SizedBox(height: 18),

          // BILLING PERSON ACTIVITY: recent documents grouped by module.
          BillingPersonActivitySection(
            salesOrders: salesOrderBillingPersons,
            invoices: invoiceBillingPersons,
            quotations: quotationBillingPersons,
            onSalesOrders: () => widget.onNavigate?.call(4),
            onInvoices: () => widget.onNavigate?.call(6),
            onQuotations: () => widget.onNavigate?.call(5),
          ),

          const SizedBox(height: 28),

          // ALL CUSTOMER AND DEALER BALANCES, INCLUDING INACTIVE PARTIES
          PendingPaymentsCard(
            payments: pendingPayments,
            totalPending: pendingPaymentTotal,
          ),

          const SizedBox(height: 18),

          // QUICK ACTIONS
          const Text(
            'Quick Actions',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 15),

          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              QuickActionButton(
                title: 'New Quotation',
                icon: Icons.request_quote_outlined,
                onTap: () => widget.onNavigate?.call(5),
              ),
              QuickActionButton(
                title: 'New Sales Order',
                icon: Icons.shopping_cart_outlined,
                onTap: () => widget.onNavigate?.call(4),
              ),
              QuickActionButton(
                title: 'Create Invoice',
                icon: Icons.receipt_long_outlined,
                onTap: () => widget.onNavigate?.call(6),
              ),
              QuickActionButton(
                title: 'Add Product',
                icon: Icons.add_box_outlined,
                onTap: () => widget.onNavigate?.call(1),
              ),
              QuickActionButton(
                title: 'Record Payment',
                icon: Icons.payments_outlined,
                onTap: () => widget.onNavigate?.call(7),
              ),
              QuickActionButton(
                title: 'Stock Entry',
                icon: Icons.inventory_outlined,
                onTap: () => widget.onNavigate?.call(2),
              ),
              QuickActionButton(
                title: 'Customers',
                icon: Icons.people_alt_outlined,
                onTap: () => widget.onNavigate?.call(3),
              ),
              QuickActionButton(
                title: 'Purchases',
                icon: Icons.shopping_bag_outlined,
                onTap: () => widget.onNavigate?.call(8),
              ),
              QuickActionButton(
                title: 'Returns',
                icon: Icons.assignment_return_outlined,
                onTap: () => widget.onNavigate?.call(9),
              ),
            ],
          ),

          const SizedBox(height: 28),

          // NEW FEATURE: ORDER DELIVERY TRACKER + REORDER SUGGESTIONS
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 900) {
                return Column(
                  children: [
                    OrderDeliveryTracker(orders: recentOrders),
                    const SizedBox(height: 18),
                    ReorderSuggestionsCard(products: lowStockProducts),
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: OrderDeliveryTracker(orders: recentOrders),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    flex: 2,
                    child: ReorderSuggestionsCard(products: lowStockProducts),
                  ),
                ],
              );
            },
          ),

          const SizedBox(height: 28),

          // TABLES (EXISTING FEATURE - UNCHANGED)
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 900) {
                return Column(
                  children: [
                    RecentOrdersCard(
                      orders: recentOrders,
                      onViewAll: () => widget.onNavigate?.call(4),
                    ),
                    const SizedBox(height: 20),
                    InventoryAlertCard(products: lowStockProducts),
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 2,
                    child: RecentOrdersCard(
                      orders: recentOrders,
                      onViewAll: () => widget.onNavigate?.call(4),
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: InventoryAlertCard(
                      products: lowStockProducts,
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

// =====================================================
// NEW DASHBOARD FEATURES - UI BUILT FROM EXISTING API DATA
// =====================================================

class DashboardModuleOverview extends StatelessWidget {
  final Map<String, dynamic> summary;
  final void Function(int)? onNavigate;

  const DashboardModuleOverview({
    super.key,
    required this.summary,
    this.onNavigate,
  });

  int _number(String key) => int.tryParse('${summary[key] ?? 0}') ?? 0;
  String _currency(String key) {
    final value = double.tryParse('${summary[key] ?? 0}') ?? 0;
    return '\u{20B9}${value.toStringAsFixed(0)}';
  }

  @override
  Widget build(BuildContext context) {
    final customerTotal = _number('active_customers') + _number('inactive_customers');
    final dealerTotal = _number('active_dealers') + _number('inactive_dealers');
    final items = <({String title, String value, String detail, IconData icon, int route})>[
      (title: 'Customers', value: '$customerTotal', detail: '${_number('active_customers')} active \u2022 ${_number('inactive_customers')} inactive', icon: Icons.people_alt_outlined, route: 3),
      (title: 'Dealers', value: '$dealerTotal', detail: '${_number('active_dealers')} active \u2022 ${_number('inactive_dealers')} inactive', icon: Icons.storefront_outlined, route: 3),
      (title: 'Quotations', value: '${_number('total_quotations')}', detail: 'Not cancelled', icon: Icons.request_quote_outlined, route: 5),
      (title: 'Invoices', value: '${_number('total_invoices')}', detail: 'Issued invoices', icon: Icons.receipt_long_outlined, route: 6),
      (title: 'Payments Collected', value: _currency('total_collected'), detail: 'Successful receipts', icon: Icons.payments_outlined, route: 7),
      (title: 'Purchases', value: _currency('total_purchases'), detail: 'Received purchases', icon: Icons.shopping_bag_outlined, route: 8),
      (title: 'Returns', value: '${_number('sales_returns') + _number('purchase_returns')}', detail: 'Sales + purchase returns', icon: Icons.assignment_return_outlined, route: 9),
      (title: 'Suppliers', value: '${_number('active_suppliers')}', detail: 'Active suppliers', icon: Icons.local_shipping_outlined, route: 8),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE1EAF3)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Business Module Overview', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          const Text('Live counts and totals from your connected modules', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          const SizedBox(height: 14),
          LayoutBuilder(builder: (context, constraints) {
            final columns = constraints.maxWidth >= 1050 ? 4 : constraints.maxWidth >= 600 ? 2 : 1;
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: items.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                mainAxisExtent: 82,
              ),
              itemBuilder: (context, index) {
                final item = items[index];
                return InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => onNavigate?.call(item.route),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      border: Border.all(color: const Color(0xFFE1EAF3)),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(children: [
                      Icon(item.icon, color: AppColors.woodBrown, size: 22),
                      const SizedBox(width: 10),
                      Expanded(child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 3),
                          Text(item.value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                          Text(item.detail, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                        ],
                      )),
                      const Icon(Icons.chevron_right, size: 16, color: AppColors.textSecondary),
                    ]),
                  ),
                );
              },
            );
          }),
        ],
      ),
    );
  }
}

class DashboardActionCenter extends StatelessWidget {
  final int pendingPaymentCount;
  final int lowStockCount;
  final dynamic activeOrders;
  final void Function(int)? onNavigate;

  const DashboardActionCenter({
    super.key,
    required this.pendingPaymentCount,
    required this.lowStockCount,
    required this.activeOrders,
    this.onNavigate,
  });

  @override
  Widget build(BuildContext context) {
    final orderCount = int.tryParse(activeOrders.toString()) ?? 0;
    final actions = <_DashboardActionItem>[
      if (pendingPaymentCount > 0)
        _DashboardActionItem(
          icon: Icons.payments_outlined,
          color: const Color(0xFFD97706),
          title: '$pendingPaymentCount payment${pendingPaymentCount == 1 ? '' : 's'} need follow-up',
          subtitle: 'Review outstanding customer and dealer balances',
          onTap: () => onNavigate?.call(7),
        ),
      if (lowStockCount > 0)
        _DashboardActionItem(
          icon: Icons.inventory_2_outlined,
          color: const Color(0xFF16805D),
          title: '$lowStockCount product${lowStockCount == 1 ? '' : 's'} running low',
          subtitle: 'Check stock and plan replenishment',
          onTap: () => onNavigate?.call(2),
        ),
      if (orderCount > 0)
        _DashboardActionItem(
          icon: Icons.local_shipping_outlined,
          color: const Color(0xFF1769AA),
          title: '$orderCount active order${orderCount == 1 ? '' : 's'}',
          subtitle: 'Review orders and delivery progress',
          onTap: () => onNavigate?.call(4),
        ),
    ];

    return _NewDashboardPanel(
      title: 'Action Center',
      subtitle: 'Quick links to items that may need attention',
      icon: Icons.notifications_active_outlined,
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: actions.isEmpty ? const Color(0xFFE8F5EE) : const Color(0xFFFFF3DE),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          actions.isEmpty ? 'All clear' : '${actions.length} items',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: actions.isEmpty ? const Color(0xFF16805D) : const Color(0xFF9A5B00),
          ),
        ),
      ),
      child: actions.isEmpty
          ? const _DashboardEmptyHint(
              icon: Icons.check_circle_outline,
              text: 'No urgent items from the current dashboard data.',
            )
          : Column(
              children: actions.map((item) => _DashboardActionRow(item: item)).toList(),
            ),
    );
  }
}

class _DashboardActionItem {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _DashboardActionItem({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
}

class _DashboardActionRow extends StatelessWidget {
  final _DashboardActionItem item;
  const _DashboardActionRow({required this.item});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        color: const Color(0xFFF6F9FC),
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: item.onTap,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: item.color.withOpacity(.10),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(item.icon, color: item.color, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 3),
                      Text(item.subtitle, style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, size: 18, color: AppColors.textSecondary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SalesTrendCard extends StatelessWidget {
  final List<dynamic> orders;
  const SalesTrendCard({
    super.key,
    List<dynamic>? orders,
  }) : orders = orders ?? const <dynamic>[];

  DateTime? _orderDate(Map<String, dynamic> order) {
    final raw = order['order_date'] ?? order['created_at'] ?? order['date'] ?? order['createdAt'];
    if (raw == null) return null;
    return DateTime.tryParse(raw.toString())?.toLocal();
  }

  double _orderAmount(Map<String, dynamic> order) {
    return double.tryParse((order['total_amount'] ?? order['total'] ?? order['amount'] ?? 0).toString()) ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day).subtract(const Duration(days: 6));
    final buckets = List<double>.filled(7, 0);
    var hasDateData = false;
    for (final item in orders) {
      if (item is! Map) continue;
      final order = Map<String, dynamic>.from(item);
      final date = _orderDate(order);
      if (date == null) continue;
      hasDateData = true;
      final day = DateTime(date.year, date.month, date.day);
      final index = day.difference(start).inDays;
      if (index >= 0 && index < 7) buckets[index] += _orderAmount(order);
    }
    final maxValue = buckets.fold<double>(0, (a, b) => a > b ? a : b);
    final total = buckets.fold<double>(0, (a, b) => a + b);

    return _NewDashboardPanel(
      title: 'Sales Trend',
      subtitle: 'Last 7 days \u2022 issued invoice sales from PostgreSQL',
      icon: Icons.show_chart,
      trailing: Text('\u{20B9}${total.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.woodBrown)),
      child: !hasDateData
          ? const _DashboardEmptyHint(
              icon: Icons.insert_chart_outlined,
              text: 'Trend will appear when recent order records include an order date and total amount.',
            )
          : SizedBox(
              height: 150,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(7, (index) {
                  final date = start.add(Duration(days: index));
                  final barHeight = maxValue <= 0 ? 5.0 : (buckets[index] / maxValue * 92).clamp(5.0, 92.0).toDouble();
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(buckets[index] == 0 ? 'â€”' : buckets[index].toStringAsFixed(0), style: const TextStyle(fontSize: 9, color: AppColors.textSecondary)),
                          const SizedBox(height: 5),
                          Container(
                            height: barHeight,
                            decoration: BoxDecoration(
                              color: AppColors.woodBrown.withOpacity(index == 6 ? 1 : .55),
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(['M','T','W','T','F','S','S'][date.weekday - 1], style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                        ],
                      ),
                    ),
                  );
                }),
              ),
            ),
    );
  }
}

class OrderDeliveryTracker extends StatelessWidget {
  final List<dynamic> orders;
  const OrderDeliveryTracker({
    super.key,
    List<dynamic>? orders,
  }) : orders = orders ?? const <dynamic>[];

  @override
  Widget build(BuildContext context) {
    int confirmed = 0, production = 0, ready = 0, delivered = 0;
    for (final item in orders) {
      if (item is! Map) continue;
      final order = Map<String, dynamic>.from(item);
      final status = (order['delivery_status'] ?? order['status'] ?? '').toString().toLowerCase();
      if (status.contains('deliver') || status.contains('complete')) {
        delivered++;
      } else if (status.contains('ready') || status.contains('dispatch')) {
        ready++;
      } else if (status.contains('production') || status.contains('process')) {
        production++;
      } else if (status.isNotEmpty) {
        confirmed++;
      }
    }
    final stages = [
      ('Confirmed', confirmed, const Color(0xFF1769AA)),
      ('In progress', production, const Color(0xFFD97706)),
      ('Ready / Dispatch', ready, const Color(0xFF7C3AED)),
      ('Delivered', delivered, const Color(0xFF16805D)),
    ];
    return _NewDashboardPanel(
      title: 'Order Delivery Tracker',
      subtitle: 'Order status overview from recent order records',
      icon: Icons.local_shipping_outlined,
      child: orders.isEmpty
          ? const _DashboardEmptyHint(icon: Icons.local_shipping_outlined, text: 'No recent orders available to track.')
          : Column(
              children: stages.map((stage) {
                final count = stage.$2;
                final color = stage.$3;
                final maxCount = stages.fold<int>(0, (m, item) => m > item.$2 ? m : item.$2);
                final fraction = maxCount == 0 ? 0.0 : count / maxCount;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(children: [
                    SizedBox(width: 105, child: Text(stage.$1, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary))),
                    Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: fraction, minHeight: 9, backgroundColor: const Color(0xFFEAF0F6), valueColor: AlwaysStoppedAnimation<Color>(color)))),
                    const SizedBox(width: 12),
                    SizedBox(width: 22, child: Text('$count', textAlign: TextAlign.end, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
                  ]),
                );
              }).toList(),
            ),
    );
  }
}

class ReorderSuggestionsCard extends StatelessWidget {
  final List<dynamic> products;
  const ReorderSuggestionsCard({
    super.key,
    List<dynamic>? products,
  }) : products = products ?? const <dynamic>[];

  @override
  Widget build(BuildContext context) {
    return _NewDashboardPanel(
      title: 'Reorder Suggestions',
      subtitle: 'Low-stock items to review',
      icon: Icons.add_shopping_cart_outlined,
      child: products.isEmpty
          ? const _DashboardEmptyHint(icon: Icons.inventory_outlined, text: 'No low-stock products in the current data.')
          : Column(
              children: products.take(4).map((item) {
                if (item is! Map) return const SizedBox.shrink();
                final product = Map<String, dynamic>.from(item);
                final name = (product['product_name'] ?? product['name'] ?? product['product'] ?? 'Product').toString();
                final stock = product['stock_quantity'] ?? product['quantity'] ?? product['stock'] ?? product['available_stock'];
                final minimum = product['minimum_stock'] ?? product['min_stock'] ?? product['reorder_level'];
                final stockText = stock == null ? 'Stock: check inventory' : 'Stock: $stock${minimum == null ? '' : ' \u2022 Minimum: $minimum'}';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: const Color(0xFFF6F9FC), borderRadius: BorderRadius.circular(9)),
                    child: Row(children: [
                      const Icon(Icons.chair_outlined, size: 18, color: AppColors.woodBrown),
                      const SizedBox(width: 8),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 3),
                        Text(stockText, style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                      ])),
                    ]),
                  ),
                );
              }).toList(),
            ),
    );
  }
}

class _NewDashboardPanel extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Widget child;
  final Widget? trailing;

  const _NewDashboardPanel({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.child,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE1EAF3)),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 34, height: 34, decoration: BoxDecoration(color: AppColors.woodBrown.withOpacity(.09), borderRadius: BorderRadius.circular(9)), child: Icon(icon, color: AppColors.woodBrown, size: 19)),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
            const SizedBox(height: 3),
            Text(subtitle, style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
          ])),
          if (trailing != null) trailing!,
        ]),
        const SizedBox(height: 14),
        child,
      ]),
    );
  }
}

class _DashboardEmptyHint extends StatelessWidget {
  final IconData icon;
  final String text;
  const _DashboardEmptyHint({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
      decoration: BoxDecoration(color: const Color(0xFFF6F9FC), borderRadius: BorderRadius.circular(10)),
      child: Row(children: [
        Icon(icon, color: AppColors.textSecondary, size: 20),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary))),
      ]),
    );
  }
}

// =====================================================
// BUSINESS PULSE
// =====================================================

class BusinessPulse extends StatelessWidget {
  final void Function(int)? onNavigate;
  final int overdueCount;
  final int lowStockCount;
  final dynamic activeOrders;

  const BusinessPulse({
    super.key,
    this.onNavigate,
    this.overdueCount = 0,
    this.lowStockCount = 0,
    this.activeOrders = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF3FC),
        border: Border.all(color: const Color(0xFFC7DDF5)),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF123D68).withOpacity(0.045),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.auto_awesome, color: AppColors.woodBrown),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Business Pulse',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Text(
                'TODAY',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Important items that may need your attention',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 14),
          _PulseActionRow(
            icon: Icons.warning_amber_rounded,
            iconColor: AppColors.warning,
            title: 'Pending Payments ($overdueCount)',
            detail: 'Review customers with pending payments',
            onTap: () => onNavigate?.call(7),
          ),
          const SizedBox(height: 8),
          _PulseActionRow(
            icon: Icons.inventory_2_outlined,
            iconColor: AppColors.success,
            title: 'Low Stock Products ($lowStockCount)',
            detail: 'Check inventory and restock products',
            onTap: () => onNavigate?.call(2),
          ),
          const SizedBox(height: 8),
          _PulseActionRow(
            icon: Icons.local_shipping_outlined,
            iconColor: const Color(0xFF0874D1),
            title: 'Orders in Progress ($activeOrders)',
            detail: 'Review orders and update delivery status',
            onTap: () => onNavigate?.call(4),
          ),
        ],
      ),
    );
  }
}

class _PulseActionRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String detail;
  final VoidCallback onTap;

  const _PulseActionRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.detail,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          child: Row(
            children: [
              Icon(icon, color: iconColor, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detail,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right,
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =====================================================
// STAT CARD
// =====================================================

// =====================================================
// FURNITURE DASHBOARD HERO
// =====================================================

class _FurnitureDashboardBanner extends StatelessWidget {
  final VoidCallback onCreateInvoice;

  const _FurnitureDashboardBanner({
    required this.onCreateInvoice,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 190,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: const Color(0xFF07324F),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0A3150).withOpacity(0.12),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/furniture_dashboard_banner.png',
            fit: BoxFit.cover,
            alignment: Alignment.centerRight,
            errorBuilder: (context, error, stackTrace) {
              return const ColoredBox(color: Color(0xFF07324F));
            },
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  const Color(0xFF052D49).withOpacity(0.94),
                  const Color(0xFF052D49).withOpacity(0.72),
                  const Color(0xFF052D49).withOpacity(0.08),
                ],
                stops: const [0.0, 0.48, 1.0],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 22),
            child: Align(
              alignment: Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Premium Furniture',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 29,
                        fontWeight: FontWeight.bold,
                        height: 1.08,
                      ),
                    ),
                    const SizedBox(height: 2),
                    RichText(
                      maxLines: 1,
                      text: const TextSpan(
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 29,
                          fontWeight: FontWeight.bold,
                          height: 1.08,
                        ),
                        children: [
                          TextSpan(text: 'for '),
                          TextSpan(
                            text: 'Better Living',
                            style: TextStyle(color: Color(0xFF72D51B)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Sales  \u2022  Inventory  \u2022  Orders  \u2022  Billing',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Color(0xFFD3EFFB),
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'All in One Place',
                      style: TextStyle(
                        color: Color(0xFFD3EFFB),
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class StatCard extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;

  const StatCard({
    super.key,
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE1EAF3)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF123D68).withOpacity(0.06),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            height: 42,
            width: 42,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _CardFitText(
                  text: title,
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(height: 3),
                _CardFitText(
                  text: value,
                  fontSize: 20,
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.bold,
                ),
                const SizedBox(height: 2),
                _CardFitText(
                  text: subtitle,
                  fontSize: 10,
                  color: color,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CardFitText extends StatelessWidget {
  final String text;
  final double fontSize;
  final Color color;
  final FontWeight fontWeight;

  const _CardFitText({
    required this.text,
    required this.fontSize,
    required this.color,
    this.fontWeight = FontWeight.normal,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          text,
          maxLines: 1,
          softWrap: false,
          style: TextStyle(
            fontSize: fontSize,
            color: color,
            fontWeight: fontWeight,
            height: 1.0,
          ),
        ),
      ),
    );
  }
}

// =====================================================
// QUICK ACTION
// =====================================================

class QuickActionButton extends StatelessWidget {
  final String title;
  final IconData icon;
  final VoidCallback? onTap;

  const QuickActionButton({
    super.key,
    required this.title,
    required this.icon,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 15,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: const Color(0xFFE1EAF3)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: AppColors.woodBrown),
            const SizedBox(width: 10),
            Text(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =====================================================
// PENDING PAYMENTS
// =====================================================

class PendingPaymentsCard extends StatelessWidget {
  final List<dynamic> payments;
  final dynamic totalPending;

  const PendingPaymentsCard({
    super.key,
    List<dynamic>? payments,
    this.totalPending = 0,
  }) : payments = payments ?? const <dynamic>[];

  String amount(dynamic value) {
    final number = double.tryParse(value?.toString() ?? '') ?? 0;
    return '\u{20B9}${number.toStringAsFixed(2)}';
  }

  String getPhone(Map<String, dynamic> payment) {
    final rawPhone = (payment['phone'] ??
            payment['mobile'] ??
            payment['phone_number'] ??
            payment['mobile_number'] ??
            payment['customer_phone'] ??
            '')
        .toString()
        .trim();

    var phone = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (phone.startsWith('0') && phone.length == 11) phone = phone.substring(1);
    if (phone.length == 10) phone = '91$phone';
    return phone;
  }

  String reminderMessage(Map<String, dynamic> payment) {
    final customerName = (payment['customer_name'] ??
            payment['name'] ??
            payment['customer'] ??
            'Customer')
        .toString();
    final invoiceNumber = (payment['invoice_number'] ??
            payment['invoice'] ??
            payment['invoice_no'] ??
            '')
        .toString();
    final pendingAmount = payment['pending_amount'] ??
        payment['balance_amount'] ??
        payment['amount'] ??
        payment['total_pending'] ??
        0;

    return 'Dear $customerName,\\n\\n'
        'Greetings from Valarmathi Industries!\\n\\n'
        'This is a friendly reminder regarding your pending payment of '
        '${amount(pendingAmount)}'
        '${invoiceNumber.isNotEmpty ? ' for Invoice #$invoiceNumber' : ''}.\\n\\n'
        'Kindly arrange the payment at your earliest convenience.\\n\\n'
        'Thank you for your business.\\n'
        'Valarmathi Industries';
  }

  Future<void> showReminderOptions(
    BuildContext context,
    Map<String, dynamic> payment,
  ) async {
    final phone = getPhone(payment);
    if (phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Customer phone number is not available.')),
      );
      return;
    }

    if (!context.mounted) return;
    final channel = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          'Send Payment Reminder',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w600,
            color: Color(0xFF174477),
          ),
        ),
        content: const Text(
          'Choose how you want to remind the customer:',
          style: TextStyle(fontSize: 17, color: Color(0xFF174477)),
        ),
        actionsAlignment: MainAxisAlignment.spaceBetween,
        actionsPadding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.pop(dialogContext, 'whatsapp'),
            icon: const Icon(Icons.chat, color: Color(0xFF25D366), size: 22),
            label: const Text(
              'WhatsApp Reminder',
              style: TextStyle(color: Color(0xFF075BB5), fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ),
          TextButton.icon(
            onPressed: () => Navigator.pop(dialogContext, 'sms'),
            icon: const Icon(Icons.sms_outlined, color: Colors.blue, size: 22),
            label: const Text(
              'SMS Reminder',
              style: TextStyle(color: Color(0xFF075BB5), fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text(
              'Cancel',
              style: TextStyle(color: Color(0xFF075BB5), fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );

    if (channel == null || !context.mounted) return;

    // SMS is kept as a popup option, but no SMS provider is configured.
    if (channel == 'sms') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('SMS sending is not configured. WhatsApp Reminder is available.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // Open WhatsApp directly from the frontend. No backend is required.
    final message = reminderMessage(payment);
    final whatsappUri = Uri.parse(
      'https://wa.me/$phone?text=${Uri.encodeComponent(message)}',
    );

    final launched = await launchUrl(
      whatsappUri,
      mode: LaunchMode.externalApplication,
    );
    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          launched
              ? 'WhatsApp opened. Press Send to deliver the reminder.'
              : 'Could not open WhatsApp. Please check your browser settings.',
        ),
        backgroundColor: launched ? Colors.green : Colors.red,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final safePayments = payments
        .whereType<Map>()
        .map((payment) => Map<String, dynamic>.from(payment))
        .toList();

    final customerPending = safePayments
        .where((payment) => (payment['party_type'] ?? 'customer') == 'customer')
        .fold<double>(
          0,
          (sum, payment) => sum +
              (double.tryParse('${payment['pending_amount'] ?? 0}') ?? 0),
        );
    final dealerPending = safePayments
        .where((payment) => (payment['party_type'] ?? '') == 'dealer')
        .fold<double>(
          0,
          (sum, payment) => sum +
              (double.tryParse('${payment['pending_amount'] ?? 0}') ?? 0),
        );

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE1EAF3)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.account_balance_wallet_outlined,
                color: AppColors.warning,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Customer & Dealer Pending Payments',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(
                'Total: ${amount(totalPending)}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.warning,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              Text(
                'Customers: ${amount(customerPending)}',
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
              ),
              Text(
                'Dealers: ${amount(dealerPending)}',
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (safePayments.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Center(
                child: Text('No customer or dealer pending payments'),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 1100
                    ? 3
                    : constraints.maxWidth >= 650
                        ? 2
                        : 1;
                final cardWidth = (constraints.maxWidth - (columns - 1) * 12) / columns;

                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: safePayments.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    mainAxisExtent: columns == 1 ? 164 : 170,
                  ),
                  itemBuilder: (context, index) {
                    final payment = safePayments[index];
                    final customerName = payment['customer_name'] ?? payment['name'] ?? 'Customer';
                    final invoiceNumber = payment['invoice_number'] ?? payment['invoice'] ?? '-';
                    final pendingAmount = payment['pending_amount'] ?? payment['balance_amount'] ?? payment['amount'] ?? 0;
                    final overdueDays = payment['overdue_days'] ?? 0;
                    final phone = (payment['phone'] ?? payment['mobile'] ?? payment['phone_number'] ?? payment['mobile_number'] ?? payment['customer_phone'] ?? '').toString();

                    return Container(
                      width: cardWidth,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        border: Border.all(color: const Color(0xFFE1EAF3)),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  customerName.toString(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.textPrimary),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                amount(pendingAmount),
                                style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.error, fontSize: 14),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text('Invoice: $invoiceNumber', maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                          Text(
                            '${(payment['party_type'] ?? 'customer').toString().toLowerCase() == 'dealer' ? 'Dealer' : 'Customer'} \u2022 ${(payment['is_active'] == true) ? 'Active' : 'Inactive'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: payment['is_active'] == true ? AppColors.success : AppColors.textSecondary,
                            ),
                          ),
                          if (phone.isNotEmpty)
                            Text(phone, maxLines: 1, overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                          const Spacer(),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  overdueDays is num && overdueDays > 0 ? '$overdueDays days overdue' : 'Payment pending',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12, color: AppColors.error),
                                ),
                              ),
                              const SizedBox(width: 6),
                              ElevatedButton.icon(
                                onPressed: phone.trim().isEmpty ? null : () => showReminderOptions(context, payment),
                                icon: const Icon(
                                  Icons.notifications_none_rounded,
                                  size: 17,
                                ),
                                label: const Text(
                                  'Reminder',
                                  style: TextStyle(fontSize: 14),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF25D366),
                                  foregroundColor: Colors.white,
                                  minimumSize: Size.zero,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  visualDensity: VisualDensity.compact,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
        ],
      ),
    );
  }
}

// =====================================================
// BILLING PERSON ACTIVITY
// =====================================================

class BillingPersonActivitySection extends StatelessWidget {
  final List<dynamic> salesOrders;
  final List<dynamic> invoices;
  final List<dynamic> quotations;
  final VoidCallback? onSalesOrders;
  final VoidCallback? onInvoices;
  final VoidCallback? onQuotations;

  const BillingPersonActivitySection({
    super.key,
    required this.salesOrders,
    required this.invoices,
    required this.quotations,
    this.onSalesOrders,
    this.onInvoices,
    this.onQuotations,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cards = [
          _BillingPersonDocumentCard(
            title: 'Sales Orders',
            icon: Icons.shopping_cart_outlined,
            documents: salesOrders,
            onViewAll: onSalesOrders,
            documentNumberKey: 'document_number',
          ),
          _BillingPersonDocumentCard(
            title: 'Invoices',
            icon: Icons.receipt_long_outlined,
            documents: invoices,
            onViewAll: onInvoices,
            documentNumberKey: 'document_number',
          ),
          _BillingPersonDocumentCard(
            title: 'Quotations',
            icon: Icons.request_quote_outlined,
            documents: quotations,
            onViewAll: onQuotations,
            documentNumberKey: 'document_number',
          ),
        ];

        if (constraints.maxWidth < 1000) {
          return Column(
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                cards[i],
                if (i != cards.length - 1) const SizedBox(height: 14),
              ],
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < cards.length; i++) ...[
              Expanded(child: cards[i]),
              if (i != cards.length - 1) const SizedBox(width: 14),
            ],
          ],
        );
      },
    );
  }
}

class _BillingPersonDocumentCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<dynamic> documents;
  final VoidCallback? onViewAll;
  final String documentNumberKey;

  const _BillingPersonDocumentCard({
    required this.title,
    required this.icon,
    required this.documents,
    required this.documentNumberKey,
    this.onViewAll,
  });

  String _value(Map<String, dynamic> row, List<String> keys,
      {String fallback = '-'}) {
    for (final key in keys) {
      final value = row[key];
      if (value != null && value.toString().trim().isNotEmpty) {
        return value.toString();
      }
    }
    return fallback;
  }

  String _date(dynamic value) {
    if (value == null) return '-';
    final parsed = DateTime.tryParse(value.toString());
    if (parsed == null) return value.toString();
    final local = parsed.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/${local.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE1EAF3)),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 35,
                height: 35,
                decoration: BoxDecoration(
                  color: AppColors.woodBrown.withOpacity(.09),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: AppColors.woodBrown, size: 19),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              TextButton(
                onPressed: onViewAll,
                child: const Text('View all', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (documents.isEmpty)
            const _DashboardEmptyHint(
              icon: Icons.person_outline,
              text: 'No recent documents found.',
            )
          else
            ...documents.take(5).map((item) {
              if (item is! Map) return const SizedBox.shrink();
              final row = Map<String, dynamic>.from(item);
              final number = _value(row, [documentNumberKey, 'order_number', 'invoice_no', 'quotation_no', 'order_no']);
              final party = _value(row, ['customer_name', 'party_name']);
              final person = _value(row, ['billing_person_name', 'created_by_name'], fallback: 'Not assigned');
              final date = _date(row['document_date'] ?? row['order_date'] ?? row['invoice_date'] ?? row['quotation_date']);
              final status = _value(row, ['status'], fallback: '');
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => _showBillingDetails(
                      context,
                      row: row,
                      moduleTitle: title,
                      documentNumber: number,
                      customerName: party,
                      billingPerson: person,
                      documentDate: date,
                      status: status,
                    ),
                    child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF6F9FC),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              number,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                            ),
                          ),
                          if (status.isNotEmpty)
                            Text(
                              status.toUpperCase(),
                              style: const TextStyle(fontSize: 9, color: AppColors.textSecondary, fontWeight: FontWeight.w700),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        party,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          const Icon(Icons.person_outline, size: 14, color: AppColors.woodBrown),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'Billing person: $person',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                            ),
                          ),
                          Text(date, style: const TextStyle(fontSize: 9, color: AppColors.textSecondary)),
                        ],
                      ),
                    ],
                  ),
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  void _showBillingDetails(
    BuildContext context, {
    required Map<String, dynamic> row,
    required String moduleTitle,
    required String documentNumber,
    required String customerName,
    required String billingPerson,
    required String documentDate,
    required String status,
  }) {
    String field(List<String> keys, {String fallback = '-'}) {
      for (final key in keys) {
        final value = row[key];
        if (value != null && value.toString().trim().isNotEmpty) {
          return value.toString();
        }
      }
      return fallback;
    }

    final amount = field(['grand_total', 'total_amount', 'total', 'net_amount', 'amount']);
    final currencyAmount = amount == '-' ? amount : '\u{20B9}$amount';
    final details = <MapEntry<String, String>>[
      MapEntry('Document Number', documentNumber),
      MapEntry('Customer', customerName),
      MapEntry('Billing Person', billingPerson),
      MapEntry('Date', documentDate),
      MapEntry('Amount', currencyAmount),
      MapEntry('Status', status.isEmpty ? '-' : status),
      MapEntry('Phone', field(['customer_phone', 'party_phone', 'phone'])),
      MapEntry('Email', field(['customer_email', 'party_email', 'email'])),
      MapEntry('Notes', field(['notes', 'remarks', 'description'])),
    ];

    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.woodBrown.withOpacity(.10),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.receipt_long_outlined, color: AppColors.woodBrown),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('$moduleTitle Details', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 3),
                          Text(documentNumber, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                        ],
                      ),
                    ),
                    IconButton(onPressed: () => Navigator.pop(dialogContext), icon: const Icon(Icons.close)),
                  ],
                ),
                const SizedBox(height: 14),
                const Divider(),
                const SizedBox(height: 5),
                ...details.map((entry) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 125, child: Text(entry.key, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary))),
                      const SizedBox(width: 8),
                      Expanded(child: Text(entry.value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary))),
                    ],
                  ),
                )),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => Navigator.pop(dialogContext),
                    icon: const Icon(Icons.check),
                    label: const Text('Close'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// =====================================================
// RECENT ORDERS
// =====================================================

class RecentOrdersCard extends StatelessWidget {
  final List<dynamic> orders;
  final VoidCallback? onViewAll;

  const RecentOrdersCard({
    super.key,
    List<dynamic>? orders,
    this.onViewAll,
  }) : orders = orders ?? const <dynamic>[];

  String amount(dynamic value) {
    final number = double.tryParse(value?.toString() ?? '') ?? 0;
    return '\u{20B9}${number.toStringAsFixed(2)}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE1EAF3)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Recent Orders',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              InkWell(
                onTap: onViewAll,
                child: const Text(
                  'View All',
                  style: TextStyle(
                    color: const Color(0xFF0759A5),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (orders.whereType<Map>().isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text('No recent orders available'),
              ),
            )
          else
            ...orders.whereType<Map>().take(5).map((item) {
              final order = Map<String, dynamic>.from(item);

              final orderNumber =
                  order['order_number'] ??
                  order['order_no'] ??
                  order['id'] ??
                  '-';

              final customerName =
                  order['customer_name'] ??
                  order['name'] ??
                  'Customer';

              final productName =
                  order['product_name'] ??
                  order['product'] ??
                  '-';

              final total =
                  order['total_amount'] ??
                  order['amount'] ??
                  0;

              final status = order['status'] ?? 'Processing';

              return Padding(
                padding: const EdgeInsets.only(bottom: 15),
                child: Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            orderNumber.toString(),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            customerName.toString(),
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        productName.toString(),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        amount(total),
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    StatusBadge(status: status.toString()),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

// =====================================================
// INVENTORY ALERT
// =====================================================

class InventoryAlertCard extends StatelessWidget {
  final List<dynamic> products;

  const InventoryAlertCard({
    super.key,
    List<dynamic>? products,
  }) : products = products ?? const <dynamic>[];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE1EAF3)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.warning_amber_rounded,
                color: AppColors.warning,
              ),
              SizedBox(width: 8),
              Text(
                'Low Stock Alert',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (products.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text('No low-stock products'),
              ),
            )
          else
            ...products.take(5).map((item) {
              final product = Map<String, dynamic>.from(item as Map);

              final productName =
                  product['product_name'] ??
                  product['name'] ??
                  'Product';

              final quantity =
                  product['quantity'] ??
                  product['stock_quantity'] ??
                  0;

              final unit = product['unit'] ?? 'units';

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.inventory_2_outlined,
                      color: AppColors.woodBrown,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            productName.toString(),
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '$quantity $unit remaining',
                            style: const TextStyle(
                              color: AppColors.error,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

// =====================================================
// STATUS BADGE
// =====================================================

class StatusBadge extends StatelessWidget {
  final String status;

  const StatusBadge({
    super.key,
    required this.status,
  });

  @override
  Widget build(BuildContext context) {
    Color color;

    switch (status.toLowerCase()) {
      case 'delivered':
        color = AppColors.success;
        break;

      case 'ready':
        color = Colors.blue;
        break;

      case 'processing':
        color = AppColors.warning;
        break;

      case 'confirmed':
        color = AppColors.success;
        break;

      case 'cancelled':
        color = AppColors.error;
        break;

      default:
        color = AppColors.woodBrown;
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}


