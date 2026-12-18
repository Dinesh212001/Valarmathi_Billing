// Data models for the Reports module (pure Dart, no Flutter imports).
import '../../screens/reports/report_format.dart';

enum ReportRole { owner, branchManager, billingStaff, auditor }

extension ReportRoleX on ReportRole {
  String get label => switch (this) {
        ReportRole.owner => 'Owner',
        ReportRole.branchManager => 'Branch Manager',
        ReportRole.billingStaff => 'Billing Staff',
        ReportRole.auditor => 'Auditor',
      };
}

enum ReportCategory {
  sales,
  purchase,
  payment,
  inventory,
  production,
  gst,
  branch,
  management,
  additional,
}

extension ReportCategoryX on ReportCategory {
  String get title => switch (this) {
        ReportCategory.sales => 'Sales Reports',
        ReportCategory.purchase => 'Purchase Reports',
        ReportCategory.payment => 'Payment Reports',
        ReportCategory.inventory => 'Inventory Reports',
        ReportCategory.production => 'Production Reports',
        ReportCategory.gst => 'GST and Tax Reports',
        ReportCategory.branch => 'Overall (All Branches)',
        ReportCategory.management => 'Control and Audit',
        ReportCategory.additional => 'More Reports',
      };

  String get blurb => switch (this) {
        ReportCategory.sales => 'Invoices, customers and orders',
        ReportCategory.purchase => 'Suppliers and purchase bills',
        ReportCategory.payment => 'Collections, outstanding and advance',
        ReportCategory.inventory => 'Raw material and finished goods',
        ReportCategory.production => 'Production and material use',
        ReportCategory.gst => 'GST, HSN and tax collected',
        ReportCategory.branch => 'All branches together',
        ReportCategory.management => 'Returns, cancellations and audit',
        ReportCategory.additional => 'Lists and optional reports',
      };
}

class ReportQuery {
  final String branch; // kAllBranches or a branch name
  final DateTime start;
  final DateTime end; // inclusive

  const ReportQuery({required this.branch, required this.start, required this.end});

  bool branchOk(String b) => branch == kAllBranches || b == branch;
  bool inRange(DateTime d) => !d.isBefore(start) && !d.isAfter(end);

  /// Same-length period right before this one (for comparisons).
  ReportQuery previous() {
    final days = end.difference(start).inDays + 1;
    return ReportQuery(
      branch: branch,
      start: DateTime(start.year, start.month, start.day - days),
      end: DateTime(start.year, start.month, start.day - 1),
    );
  }

  String get rangeLabel => '${fmtDate(start)} to ${fmtDate(end)}';
}

// ------------------------------------------------------------ records

class CustomerRec {
  final String name, type, address, phone, email, dealerContact, gstin, branch;
  const CustomerRec(this.name, this.type, this.address, this.phone, this.email,
      this.dealerContact, this.gstin, this.branch);
}

class InvoiceRec {
  final String no, branch, customer, customerType, status;
  final DateTime date;
  final double taxable, cgst, sgst, igst, autoRent, total, paid;
  final String cancelledBy, cancelReason;

  const InvoiceRec({
    required this.no,
    required this.date,
    required this.branch,
    required this.customer,
    required this.customerType,
    required this.taxable,
    required this.cgst,
    required this.sgst,
    required this.igst,
    required this.autoRent,
    required this.total,
    required this.paid,
    required this.status, // Paid, Partial, Pending, Cancelled
    this.cancelledBy = '',
    this.cancelReason = '',
  });

  double get gst => cgst + sgst + igst;
  bool get cancelled => status == 'Cancelled';
  double get pending => cancelled ? 0 : total - paid;
}

class InvoiceLine {
  final String invoiceNo, branch, product, category, colour, hsn;
  final DateTime date;
  final double gstRate, taxable;
  final int qty;
  final bool interState;

  const InvoiceLine(this.invoiceNo, this.date, this.branch, this.product,
      this.category, this.colour, this.hsn, this.gstRate, this.qty, this.taxable,
      this.interState);

  double get cgst => interState ? 0 : taxable * gstRate / 200;
  double get sgst => interState ? 0 : taxable * gstRate / 200;
  double get igst => interState ? taxable * gstRate / 100 : 0;
  double get tax => cgst + sgst + igst;
}

class PaymentRec {
  final String receiptNo, branch, invoiceNo, customer, method, reference;
  final DateTime date;
  final double amount;
  const PaymentRec(this.receiptNo, this.date, this.branch, this.invoiceNo,
      this.customer, this.method, this.amount, this.reference);
}

class PurchaseRec {
  final String no, branch, supplier;
  final DateTime date;
  final double taxable, gst, total, paid;
  const PurchaseRec(this.no, this.date, this.branch, this.supplier, this.taxable,
      this.gst, this.total, this.paid);

  double get pending => total - paid;
  String get status => pending <= 0.5 ? 'Paid' : (paid <= 0 ? 'Pending' : 'Partial');
}

class AdvanceRec {
  final String orderNo, branch, customer;
  final DateTime date;
  final double orderTotal, advance, adjusted;
  const AdvanceRec(this.orderNo, this.date, this.branch, this.customer,
      this.orderTotal, this.advance, this.adjusted);
}

class OrderRec {
  final String no, branch, customer, stage; // Sales Order, Quotation, Invoice, Delivered
  final DateTime date;
  final double value;
  const OrderRec(this.no, this.date, this.branch, this.customer, this.stage, this.value);
}

class StockRec {
  final String item, kind, unit, branch; // kind: Raw Material / Finished Goods
  final double opening, inQty, outQty, minLevel;
  const StockRec(this.item, this.kind, this.unit, this.branch, this.opening,
      this.inQty, this.outQty, this.minLevel);

  double get closing => opening + inQty - outQty;
  bool get low => closing <= minLevel;
}

class MovementRec {
  final DateTime date;
  final String branch, item, kind, direction, reference; // direction: IN / OUT
  final double qty;
  const MovementRec(this.date, this.branch, this.item, this.kind, this.direction,
      this.qty, this.reference);
}

class TransferRec {
  final DateTime date;
  final String fromBranch, toBranch, item, status;
  final double qty;
  const TransferRec(this.date, this.fromBranch, this.toBranch, this.item, this.qty, this.status);
}

class ReturnRec {
  final String no, branch, type, against, party; // type: Sales / Purchase
  final DateTime date;
  final double amount;
  const ReturnRec(this.no, this.date, this.branch, this.type, this.against,
      this.party, this.amount);
}

class AuditRec {
  final DateTime time;
  final String user, role, action, record, branch;
  const AuditRec(this.time, this.user, this.role, this.action, this.record, this.branch);
}

class MaterialUse {
  final String name, unit;
  final double planned, used, wasted;
  const MaterialUse(this.name, this.unit, this.planned, this.used, this.wasted);
}

class ProductionRec {
  final String no, branch, product, status; // Completed / In Progress / Pending
  final DateTime date;
  final double plannedQty, doneQty;
  final List<MaterialUse> materials;
  const ProductionRec(this.no, this.date, this.branch, this.product,
      this.plannedQty, this.doneQty, this.status, this.materials);
}

/// Everything the reports need. A real backend fills this; `production` stays
/// null while the production module does not exist.
class ReportDataSet {
  final List<CustomerRec> customers;
  final List<InvoiceRec> invoices;
  final List<InvoiceLine> lines;
  final List<PaymentRec> payments;
  final List<PurchaseRec> purchases;
  final List<AdvanceRec> advances;
  final List<OrderRec> orders;
  final List<StockRec> stock;
  final List<MovementRec> movements;
  final List<TransferRec> transfers;
  final List<ReturnRec> returns;
  final List<AuditRec> audit;
  final List<ProductionRec>? production;

  const ReportDataSet({
    this.customers = const [],
    this.invoices = const [],
    this.lines = const [],
    this.payments = const [],
    this.purchases = const [],
    this.advances = const [],
    this.orders = const [],
    this.stock = const [],
    this.movements = const [],
    this.transfers = const [],
    this.returns = const [],
    this.audit = const [],
    this.production,
  });

  bool get hasProduction => production != null;

  ReportDataSet filtered(ReportQuery q) {
    bool ok(String b, DateTime d) => q.branchOk(b) && q.inRange(d);
    return ReportDataSet(
      customers: customers.where((c) => q.branchOk(c.branch)).toList(),
      invoices: invoices.where((i) => ok(i.branch, i.date)).toList(),
      lines: lines.where((l) => ok(l.branch, l.date)).toList(),
      payments: payments.where((p) => ok(p.branch, p.date)).toList(),
      purchases: purchases.where((p) => ok(p.branch, p.date)).toList(),
      advances: advances.where((a) => ok(a.branch, a.date)).toList(),
      orders: orders.where((o) => ok(o.branch, o.date)).toList(),
      stock: stock.where((s) => q.branchOk(s.branch)).toList(),
      movements: movements.where((m) => ok(m.branch, m.date)).toList(),
      transfers: transfers
          .where((t) =>
              (q.branchOk(t.fromBranch) || q.branchOk(t.toBranch)) && q.inRange(t.date))
          .toList(),
      returns: returns.where((r) => ok(r.branch, r.date)).toList(),
      audit: audit.where((a) => ok(a.branch, dateOnly(a.time))).toList(),
      production: production?.where((p) => ok(p.branch, p.date)).toList(),
    );
  }
}

// ------------------------------------------------------------ report output

/// A report's table. Cells are String, int, double or DateTime.
class ReportTable {
  final List<String> headers;
  final List<List<Object>> rows;
  final Set<int> moneyCols;
  final Set<int> qtyCols;
  final int? statusCol; // shown as a coloured badge
  final int? filterCol; // column used by the report specific filter
  final int? filterCol2; // optional second filter column

  const ReportTable({
    required this.headers,
    required this.rows,
    this.moneyCols = const {},
    this.qtyCols = const {},
    this.statusCol,
    this.filterCol,
    this.filterCol2,
  });

  /// Columns that get totals.
  List<int> get sumCols => <int>{...moneyCols, ...qtyCols}.toList()..sort();
}

class ReportDef {
  final String id, title, description;
  final ReportCategory category;
  final Set<ReportRole> roles;
  final bool needsProduction;
  final String? filterLabel;
  final String? filterLabel2;
  final ReportTable Function(ReportDataSet data) build;

  const ReportDef({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.roles,
    required this.build,
    this.needsProduction = false,
    this.filterLabel,
    this.filterLabel2,
  });

  bool allowedFor(ReportRole r) => roles.contains(r);
}
