// All reports. Every report is a function: ReportDataSet -> ReportTable.
// Pure Dart. The screens never contain report specific code.
import 'report_format.dart';
import '../../models/reports/report_models.dart';

// ------------------------------------------------------------- helpers

Map<K, List<T>> _group<T, K>(Iterable<T> items, K Function(T) key) {
  final m = <K, List<T>>{};
  for (final i in items) {
    (m[key(i)] ??= <T>[]).add(i);
  }
  return m;
}

Map<DateTime, List<T>> _byMonth<T>(Iterable<T> items, DateTime Function(T) date) {
  final m = _group<T, DateTime>(items, (i) {
    final d = date(i);
    return DateTime(d.year, d.month);
  });
  final keys = m.keys.toList()..sort();
  return {for (final k in keys) k: m[k]!};
}

double _sum<T>(Iterable<T> it, num Function(T) f) =>
    it.fold<double>(0, (s, e) => s + f(e));

List<InvoiceRec> _live(ReportDataSet d) =>
    d.invoices.where((i) => !i.cancelled).toList();

List<InvoiceLine> _liveLines(ReportDataSet d) {
  final nos = _live(d).map((i) => i.no).toSet();
  return d.lines.where((l) => nos.contains(l.invoiceNo)).toList();
}

int _daysOverdue(DateTime date) {
  final n = DateTime.now().difference(date).inDays - 15; // 15 day credit period
  return n > 0 ? n : 0;
}

List<T> _desc<T>(Iterable<T> items, DateTime Function(T) date) {
  final l = items.toList();
  l.sort((a, b) => date(b).compareTo(date(a)));
  return l;
}

const _methods = ['Cash', 'UPI', 'Bank Transfer', 'Cheque', 'Card'];

// ------------------------------------------------------------- A. Sales

ReportTable _salesRegister(ReportDataSet d) => ReportTable(
      headers: const ['Invoice No', 'Date', 'Branch', 'Customer', 'Type', 'Taxable', 'CGST', 'SGST', 'IGST', 'Auto Rent', 'Total', 'Status'],
      rows: _desc(d.invoices, (i) => i.date)
          .map((i) => <Object>[i.no, i.date, i.branch, i.customer, i.customerType, i.taxable,
                i.cgst, i.sgst, i.igst, i.autoRent, i.total, i.status])
          .toList(),
      moneyCols: const {5, 6, 7, 8, 9, 10},
      statusCol: 11,
      filterCol: 11,
    );

ReportTable _monthlySales(ReportDataSet d) {
  final g = _byMonth<InvoiceRec>(_live(d), (i) => i.date);
  double? prev;
  final rows = <List<Object>>[];
  g.forEach((m, l) {
    final total = _sum(l, (i) => i.total);
    final growth = prev == null || prev == 0
        ? '-'
        : '${((total - prev!) / prev! * 100).toStringAsFixed(1)}%';
    rows.add(<Object>[monthLabel(m), l.length, _sum(l, (i) => i.taxable), total, growth]);
    prev = total;
  });
  return ReportTable(
    headers: const ['Month', 'Invoices', 'Taxable', 'Total Sales', 'Growth vs Previous Month'],
    rows: rows,
    moneyCols: const {2, 3},
    qtyCols: const {1},
  );
}

ReportTable _categorySales(ReportDataSet d) {
  final g = _group<InvoiceLine, String>(_liveLines(d), (l) => l.category);
  final rows = g.entries.map((e) {
    final l = e.value;
    return <Object>[e.key, l.map((x) => x.invoiceNo).toSet().length, _sum(l, (x) => x.qty),
      _sum(l, (x) => x.taxable), _sum(l, (x) => x.tax), _sum(l, (x) => x.taxable + x.tax)];
  }).toList();
  rows.sort((a, b) => (b[5] as double).compareTo(a[5] as double));
  return ReportTable(
    headers: const ['Category', 'Invoices', 'Qty', 'Taxable', 'GST', 'Total'],
    rows: rows,
    moneyCols: const {3, 4, 5},
    qtyCols: const {1, 2},
  );
}

ReportTable _customerSales(ReportDataSet d) {
  final g = _group<InvoiceRec, String>(_live(d), (i) => i.customer);
  final rows = g.entries.map((e) {
    final l = e.value;
    return <Object>[e.key, l.first.customerType, l.length, _sum(l, (i) => i.total),
      _sum(l, (i) => i.paid), _sum(l, (i) => i.pending)];
  }).toList();
  rows.sort((a, b) => (b[3] as double).compareTo(a[3] as double));
  return ReportTable(
    headers: const ['Customer', 'Type', 'Invoices', 'Total Sales', 'Paid', 'Pending'],
    rows: rows,
    moneyCols: const {3, 4, 5},
    qtyCols: const {2},
    filterCol: 1,
  );
}

ReportTable _orderPipeline(ReportDataSet d) => ReportTable(
      headers: const ['Order No', 'Date', 'Branch', 'Customer', 'Stage', 'Value'],
      rows: _desc(d.orders, (o) => o.date)
          .map((o) => <Object>[o.no, o.date, o.branch, o.customer, o.stage, o.value])
          .toList(),
      moneyCols: const {5},
      statusCol: 4,
      filterCol: 4,
    );

ReportTable _cancelled(ReportDataSet d) => ReportTable(
      headers: const ['Invoice No', 'Date', 'Branch', 'Customer', 'Amount', 'Cancelled By', 'Reason'],
      rows: _desc(d.invoices.where((i) => i.cancelled), (i) => i.date)
          .map((i) => <Object>[i.no, i.date, i.branch, i.customer, i.total, i.cancelledBy, i.cancelReason])
          .toList(),
      moneyCols: const {4},
    );

// ------------------------------------------------------------- B. Purchase

ReportTable _purchaseRegister(ReportDataSet d) => ReportTable(
      headers: const ['Purchase No', 'Date', 'Branch', 'Supplier', 'Taxable', 'GST', 'Total', 'Paid', 'Balance', 'Status'],
      rows: _desc(d.purchases, (p) => p.date)
          .map((p) => <Object>[p.no, p.date, p.branch, p.supplier, p.taxable, p.gst, p.total,
                p.paid, p.pending, p.status])
          .toList(),
      moneyCols: const {4, 5, 6, 7, 8},
      statusCol: 9,
      filterCol: 9,
    );

ReportTable _supplierOutstanding(ReportDataSet d) => ReportTable(
      headers: const ['Supplier', 'Purchase No', 'Date', 'Branch', 'Total', 'Paid', 'Outstanding', 'Days Overdue'],
      rows: _desc(d.purchases.where((p) => p.pending > 0.5), (p) => p.date)
          .map((p) => <Object>[p.supplier, p.no, p.date, p.branch, p.total, p.paid, p.pending, _daysOverdue(p.date)])
          .toList(),
      moneyCols: const {4, 5, 6},
    );

// ------------------------------------------------------------- C. Payment

ReportTable _paymentCollection(ReportDataSet d) => ReportTable(
      headers: const ['Receipt No', 'Date', 'Branch', 'Invoice No', 'Customer', 'Method', 'Amount', 'Reference'],
      rows: _desc(d.payments, (p) => p.date)
          .map((p) => <Object>[p.receiptNo, p.date, p.branch, p.invoiceNo, p.customer, p.method, p.amount, p.reference])
          .toList(),
      moneyCols: const {6},
      filterCol: 5,
    );

ReportTable _customerOutstanding(ReportDataSet d) => ReportTable(
      headers: const ['Customer', 'Type', 'Invoice No', 'Date', 'Branch', 'Total', 'Paid', 'Pending', 'Days Overdue'],
      rows: _desc(_live(d).where((i) => i.pending > 0.5), (i) => i.date)
          .map((i) => <Object>[i.customer, i.customerType, i.no, i.date, i.branch, i.total, i.paid, i.pending, _daysOverdue(i.date)])
          .toList(),
      moneyCols: const {5, 6, 7},
      filterCol: 1,
    );

ReportTable _advance(ReportDataSet d) => ReportTable(
      headers: const ['Order No', 'Date', 'Branch', 'Customer', 'Order Total', 'Advance Received', 'Adjusted', 'Unadjusted'],
      rows: _desc(d.advances, (a) => a.date)
          .map((a) => <Object>[a.orderNo, a.date, a.branch, a.customer, a.orderTotal, a.advance, a.adjusted, a.advance - a.adjusted])
          .toList(),
      moneyCols: const {4, 5, 6, 7},
    );

ReportTable _dailyCollection(ReportDataSet d) {
  final g = _group<PaymentRec, DateTime>(d.payments, (p) => p.date);
  final keys = g.keys.toList()..sort((a, b) => b.compareTo(a));
  return ReportTable(
    headers: ['Date', 'Receipts', ..._methods, 'Total'],
    rows: keys.map((k) {
      final l = g[k]!;
      return <Object>[k, l.length,
        ..._methods.map((m) => _sum(l.where((p) => p.method == m), (p) => p.amount)),
        _sum(l, (p) => p.amount)];
    }).toList(),
    moneyCols: {for (var i = 2; i <= 2 + _methods.length; i++) i},
    qtyCols: const {1},
  );
}

ReportTable _paymentMethods(ReportDataSet d) {
  final g = _group<PaymentRec, String>(d.payments, (p) => p.method);
  final total = _sum(d.payments, (p) => p.amount);
  final rows = g.entries.map((e) {
    final amt = _sum(e.value, (p) => p.amount);
    return <Object>[e.key, e.value.length, amt,
      total > 0 ? '${(amt / total * 100).toStringAsFixed(1)}%' : '-'];
  }).toList();
  rows.sort((a, b) => (b[2] as double).compareTo(a[2] as double));
  return ReportTable(
    headers: const ['Payment Method', 'Receipts', 'Amount', 'Share'],
    rows: rows,
    moneyCols: const {2},
    qtyCols: const {1},
  );
}

// ------------------------------------------------------------- D. Inventory

List<Object> _stockRow(StockRec s) => <Object>[s.item, s.kind, s.branch, s.unit, s.opening,
      s.inQty, s.outQty, s.closing, s.minLevel, s.low ? 'Low' : 'OK'];

const _stockHeaders = ['Item', 'Type', 'Branch', 'Unit', 'Opening', 'In', 'Out', 'Closing', 'Min Level', 'Status'];

ReportTable _stockTable(Iterable<StockRec> items) => ReportTable(
      headers: _stockHeaders,
      rows: items.map(_stockRow).toList(),
      qtyCols: const {4, 5, 6, 7},
      statusCol: 9,
      filterCol: 1, // Type: Raw Material / Finished Goods
      filterCol2: 9, // Status: Low / OK
    );

ReportTable _movementTable(Iterable<MovementRec> items) => ReportTable(
      headers: const ['Date', 'Branch', 'Item', 'Type', 'Direction', 'Qty', 'Reference'],
      rows: _desc(items, (m) => m.date)
          .map((m) => <Object>[m.date, m.branch, m.item, m.kind, m.direction, m.qty, m.reference])
          .toList(),
      qtyCols: const {5},
      filterCol: 4, // In / Out
      filterCol2: 3, // Raw Material / Finished Goods
    );

ReportTable _transfers(ReportDataSet d) => ReportTable(
      headers: const ['Date', 'From Branch', 'To Branch', 'Item', 'Qty', 'Status'],
      rows: _desc(d.transfers, (t) => t.date)
          .map((t) => <Object>[t.date, t.fromBranch, t.toBranch, t.item, t.qty, t.status])
          .toList(),
      qtyCols: const {4},
      statusCol: 5,
      filterCol: 5,
    );

// ------------------------------------------------------------- E. Production

List<ProductionRec> _prod(ReportDataSet d) => d.production ?? const <ProductionRec>[];

ReportTable _productionSummary(ReportDataSet d) {
  final g = _group<ProductionRec, String>(_prod(d), (p) => p.product);
  return ReportTable(
    headers: const ['Product', 'Production Runs', 'Planned Qty', 'Completed Qty', 'Pending Qty'],
    rows: g.entries.map((e) {
      final l = e.value;
      final planned = _sum(l, (p) => p.plannedQty);
      final done = _sum(l, (p) => p.doneQty);
      return <Object>[e.key, l.length, planned, done, planned - done];
    }).toList(),
    qtyCols: const {1, 2, 3, 4},
  );
}

ReportTable _completedProduction(ReportDataSet d) => ReportTable(
      headers: const ['Production No', 'Date', 'Branch', 'Product', 'Qty Completed'],
      rows: _desc(_prod(d).where((p) => p.status == 'Completed'), (p) => p.date)
          .map((p) => <Object>[p.no, p.date, p.branch, p.product, p.doneQty])
          .toList(),
      qtyCols: const {4},
    );

ReportTable _pendingProduction(ReportDataSet d) => ReportTable(
      headers: const ['Production No', 'Date', 'Branch', 'Product', 'Planned Qty', 'Completed Qty', 'Status'],
      rows: _desc(_prod(d).where((p) => p.status != 'Completed'), (p) => p.date)
          .map((p) => <Object>[p.no, p.date, p.branch, p.product, p.plannedQty, p.doneQty, p.status])
          .toList(),
      qtyCols: const {4, 5},
      statusCol: 6,
      filterCol: 6,
    );

ReportTable _materialConsumption(ReportDataSet d) {
  final rows = <List<Object>>[];
  for (final p in _desc(_prod(d), (p) => p.date)) {
    for (final m in p.materials) {
      rows.add(<Object>[p.no, p.date, p.branch, p.product, m.name, m.unit, m.planned, m.used]);
    }
  }
  return ReportTable(
    headers: const ['Production No', 'Date', 'Branch', 'Product', 'Material', 'Unit', 'Planned Use', 'Actual Use'],
    rows: rows,
    qtyCols: const {6, 7},
  );
}

ReportTable _materialWastage(ReportDataSet d) {
  final rows = <List<Object>>[];
  for (final p in _desc(_prod(d), (p) => p.date)) {
    for (final m in p.materials.where((m) => m.wasted > 0)) {
      rows.add(<Object>[p.no, p.date, p.branch, m.name, m.unit, m.used, m.wasted,
        '${(m.wasted / m.used * 100).toStringAsFixed(1)}%']);
    }
  }
  return ReportTable(
    headers: const ['Production No', 'Date', 'Branch', 'Material', 'Unit', 'Used', 'Wasted', 'Wastage %'],
    rows: rows,
    qtyCols: const {5, 6},
  );
}

// ------------------------------------------------------------- F. GST

ReportTable _gstSummary(ReportDataSet d) {
  final g = _group<InvoiceLine, double>(_liveLines(d), (l) => l.gstRate);
  final keys = g.keys.toList()..sort();
  return ReportTable(
    headers: const ['GST Rate', 'Taxable', 'CGST', 'SGST', 'IGST', 'Total Tax'],
    rows: keys.map((k) {
      final l = g[k]!;
      return <Object>['${k.toStringAsFixed(0)}%', _sum(l, (x) => x.taxable), _sum(l, (x) => x.cgst),
        _sum(l, (x) => x.sgst), _sum(l, (x) => x.igst), _sum(l, (x) => x.tax)];
    }).toList(),
    moneyCols: const {1, 2, 3, 4, 5},
  );
}

ReportTable _hsnReport(ReportDataSet d) {
  final g = _group<InvoiceLine, String>(
      _liveLines(d), (l) => '${l.hsn}|${l.gstRate.toStringAsFixed(0)}');
  return ReportTable(
    headers: const ['HSN', 'GST Rate', 'Qty', 'Taxable', 'CGST', 'SGST', 'IGST', 'Total Tax'],
    rows: g.entries.map((e) {
      final l = e.value;
      return <Object>[l.first.hsn, '${l.first.gstRate.toStringAsFixed(0)}%', _sum(l, (x) => x.qty),
        _sum(l, (x) => x.taxable), _sum(l, (x) => x.cgst), _sum(l, (x) => x.sgst),
        _sum(l, (x) => x.igst), _sum(l, (x) => x.tax)];
    }).toList(),
    moneyCols: const {3, 4, 5, 6, 7},
    qtyCols: const {2},
  );
}

// ------------------------------------------------------------- G. Branch

List<String> _branchesIn(ReportDataSet d) => <String>{
      ...d.invoices.map((i) => i.branch),
      ...d.purchases.map((p) => p.branch),
      ...d.payments.map((p) => p.branch),
      ...d.stock.map((s) => s.branch),
    }.toList()
      ..sort();

/// One row per branch plus (automatic) grand total row: the owner's overall view.
ReportTable _branchPerformance(ReportDataSet d) {
  final live = _live(d);
  return ReportTable(
    headers: const [
      'Branch', 'Invoices', 'Sales', 'Purchases', 'Collection',
      'Customer Pending', 'Supplier Pending', 'Advance Received', 'Low Stock Items',
    ],
    rows: _branchesIn(d).map((b) {
      final inv = live.where((i) => i.branch == b).toList();
      final pur = d.purchases.where((p) => p.branch == b).toList();
      return <Object>[
        b,
        inv.length,
        _sum(inv, (i) => i.total),
        _sum(pur, (p) => p.total),
        _sum(d.payments.where((p) => p.branch == b), (p) => p.amount),
        _sum(inv, (i) => i.pending),
        _sum(pur, (p) => p.pending),
        _sum(d.advances.where((a) => a.branch == b), (a) => a.advance),
        d.stock.where((s) => s.branch == b && s.low).length,
      ];
    }).toList(),
    moneyCols: const {2, 3, 4, 5, 6, 7},
    qtyCols: const {1, 8},
  );
}

ReportTable _returnsAll(ReportDataSet d) => ReportTable(
      headers: const ['Return No', 'Date', 'Branch', 'Type', 'Against', 'Party', 'Amount'],
      rows: _desc(d.returns, (r) => r.date)
          .map((r) => <Object>[r.no, r.date, r.branch, '${r.type} Return', r.against, r.party, r.amount])
          .toList(),
      moneyCols: const {6},
      filterCol: 3,
    );

// ------------------------------------------------------------- H. Management

ReportTable _auditHistory(ReportDataSet d) => ReportTable(
      headers: const ['Time', 'Branch', 'User', 'Role', 'Action', 'Record'],
      rows: _desc(d.audit, (a) => a.time)
          .map((a) => <Object>[a.time, a.branch, a.user, a.role, a.action, a.record])
          .toList(),
      filterCol: 4,
    );

// ------------------------------------------------------------- Additional

ReportTable _customersList(ReportDataSet d) => ReportTable(
      headers: const ['Name', 'Type', 'Address', 'Phone', 'Email', 'Dealer Contact', 'GSTIN', 'Branch'],
      rows: d.customers
          .map((c) => <Object>[c.name, c.type, c.address, c.phone, c.email, c.dealerContact, c.gstin, c.branch])
          .toList(),
      filterCol: 1,
    );

ReportTable _monthlyTracking(ReportDataSet d) => ReportTable(
      headers: const ['Date', 'Invoice No', 'Branch', 'Customer', 'Taxable', 'GST', 'Total', 'Paid', 'Balance'],
      rows: _desc(_live(d), (i) => i.date)
          .map((i) => <Object>[i.date, i.no, i.branch, i.customer, i.taxable, i.gst, i.total, i.paid, i.pending])
          .toList(),
      moneyCols: const {4, 5, 6, 7, 8},
    );

ReportTable _colourSales(ReportDataSet d) {
  final g = _group<InvoiceLine, String>(_liveLines(d), (l) => l.colour);
  final rows = g.entries.map((e) {
    final l = e.value;
    return <Object>[e.key, _sum(l, (x) => x.qty), _sum(l, (x) => x.taxable), _sum(l, (x) => x.taxable + x.tax)];
  }).toList();
  rows.sort((a, b) => (b[3] as double).compareTo(a[3] as double));
  return ReportTable(
    headers: const ['Colour', 'Qty', 'Taxable', 'Total'],
    rows: rows,
    moneyCols: const {2, 3},
    qtyCols: const {1},
  );
}

ReportTable _autoRent(ReportDataSet d) => ReportTable(
      headers: const ['Invoice No', 'Date', 'Branch', 'Customer', 'Auto Rent'],
      rows: _desc(_live(d).where((i) => i.autoRent > 0), (i) => i.date)
          .map((i) => <Object>[i.no, i.date, i.branch, i.customer, i.autoRent])
          .toList(),
      moneyCols: const {4},
    );

// ------------------------------------------------------------- catalog

const _owner = ReportRole.owner;
const _mgr = ReportRole.branchManager;
const _staff = ReportRole.billingStaff;
const _aud = ReportRole.auditor;

const Map<ReportCategory, Set<ReportRole>> _defaultRoles = {
  ReportCategory.sales: {_owner, _mgr, _aud},
  ReportCategory.purchase: {_owner, _mgr, _aud},
  ReportCategory.payment: {_owner, _mgr, _aud},
  ReportCategory.inventory: {_owner, _mgr},
  ReportCategory.production: {_owner, _mgr},
  ReportCategory.gst: {_owner, _mgr, _aud},
  ReportCategory.branch: {_owner, _aud},
  ReportCategory.management: {_owner, _aud},
  ReportCategory.additional: {_owner, _mgr},
};

ReportDef _r(String id, String title, String desc, ReportCategory c,
    ReportTable Function(ReportDataSet) build,
    {Set<ReportRole>? roles, bool staff = false, bool prod = false, String? filter, String? filter2}) {
  final base = roles ?? _defaultRoles[c]!;
  return ReportDef(
    id: id,
    title: title,
    description: desc,
    category: c,
    roles: staff ? {...base, _staff} : base,
    needsProduction: prod,
    filterLabel: filter,
    filterLabel2: filter2,
    build: build,
  );
}

const _s = ReportCategory.sales;
const _p = ReportCategory.purchase;
const _pay = ReportCategory.payment;
const _inv = ReportCategory.inventory;
const _prd = ReportCategory.production;
const _g = ReportCategory.gst;
const _b = ReportCategory.branch;
const _m = ReportCategory.management;
const _x = ReportCategory.additional;

final List<ReportDef> reportCatalog = [
  // Sales
  _r('sales_register', 'Sales Register', 'Every invoice with GST split and status', _s, _salesRegister, staff: true, filter: 'Status'),
  _r('customer_sales', 'Customer-wise Sales', 'Sales, paid and pending per customer', _s, _customerSales, staff: true, filter: 'Customer / Dealer'),
  _r('monthly_sales', 'Monthly Sales Report', 'Month wise sales with growth', _s, _monthlySales),
  _r('category_sales', 'Category-wise Sales', 'Sofa, chair, table, bed, wardrobe', _s, _categorySales),
  _r('order_pipeline', 'Order Pipeline', 'Sales order to quotation to invoice to delivery', _s, _orderPipeline, staff: true, filter: 'Stage'),
  // Purchase
  _r('purchase_register', 'Purchase Register', 'Every purchase bill with balance', _p, _purchaseRegister, filter: 'Status'),
  _r('supplier_outstanding', 'Supplier Outstanding', 'Money still to be paid to suppliers', _p, _supplierOutstanding),
  // Payment
  _r('payment_collection', 'Payment Collection', 'All receipts with method and reference', _pay, _paymentCollection, staff: true, filter: 'Method'),
  _r('customer_outstanding', 'Customer Outstanding', 'Who has to pay and for how many days', _pay, _customerOutstanding, staff: true, filter: 'Customer / Dealer'),
  _r('advance', 'Advance Received', 'Advance taken and adjusted', _pay, _advance, staff: true),
  // Stock
  _r('stock_report', 'Stock Report', 'Raw material and finished goods, low stock', _inv, (d) => _stockTable(d.stock), filter: 'Type', filter2: 'Status'),
  _r('stock_movement', 'Stock Movement', 'Every stock in and out', _inv, (d) => _movementTable(d.movements), filter: 'Direction', filter2: 'Item Type'),
  _r('stock_transfer', 'Stock Transfer', 'Stock moved between branches', _inv, _transfers, filter: 'Status'),
  // Production (shown only when production data exists)
  _r('production_summary', 'Production Summary', 'What was planned and completed', _prd, _productionSummary, prod: true),
  _r('production_completed', 'Completed Production', 'Finished production runs', _prd, _completedProduction, prod: true),
  _r('production_pending', 'Pending Production', 'Production still to finish', _prd, _pendingProduction, prod: true, filter: 'Status'),
  _r('material_consumption', 'Material Consumption', 'Raw material used per production', _prd, _materialConsumption, prod: true),
  _r('material_wastage', 'Material Wastage', 'Recorded material wastage', _prd, _materialWastage, prod: true),
  // GST
  _r('gst_summary', 'GST Summary', 'Rate wise taxable value and tax', _g, _gstSummary),
  _r('hsn_report', 'HSN-wise Report', 'HSN wise quantity, taxable value and tax', _g, _hsnReport),
  // Overall
  _r('branch_performance', 'Overall Report (All Branches)', 'Sales, purchase, collection and pending of every branch with grand total', _b, _branchPerformance),
  // Control and audit
  _r('returns', 'Returns', 'Sales and purchase returns', _m, _returnsAll, roles: {_owner, _mgr, _aud}, filter: 'Type'),
  _r('cancelled', 'Cancelled Invoices', 'Cancelled bills with who and why', _m, _cancelled, roles: {_owner, _mgr, _aud}, staff: true),
  _r('audit_history', 'Audit History', 'Complete record of changes', _m, _auditHistory, filter: 'Action'),
  // More
  _r('customers_list', 'Customers and Dealers List', 'Contact list, download both or separately', _x, _customersList, staff: true, filter: 'Customer / Dealer'),
  _r('monthly_tracking', 'Monthly Tracking (invoice wise)', 'Month sales, paid and balance', _x, _monthlyTracking),
  _r('colour_sales', 'Colour-wise Sales', 'Which colours sell more', _x, _colourSales),
  _r('auto_rent', 'Auto Rent', 'Transport charges on invoices', _x, _autoRent),
  _r('daily_collection', 'Daily Collection', 'Day wise collection by method', _x, _dailyCollection, roles: {_owner, _mgr}),
  _r('payment_methods', 'Payment Methods', 'Cash, UPI, bank transfer and cheque split', _x, _paymentMethods, roles: {_owner, _mgr}),
];

/// Reports this role may open. Production reports only when production data exists.
List<ReportDef> reportsFor(ReportRole role, {required bool hasProduction}) =>
    reportCatalog
        .where((r) => r.allowedFor(role) && (!r.needsProduction || hasProduction))
        .toList();

ReportDef reportById(String id) => reportCatalog.firstWhere((r) => r.id == id);
