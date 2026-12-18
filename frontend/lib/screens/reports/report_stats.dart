// Numbers for the dashboard cards and charts (pure Dart).
import '../../models/reports/report_models.dart';

DateTime _month(DateTime d) => DateTime(d.year, d.month);

class DashboardStats {
  final double sales, purchases, collected, customerOutstanding, supplierOutstanding, advance;
  final int invoices, lowStock;
  final Map<DateTime, double> salesByMonth, purchasesByMonth, collectionByDay;
  final Map<String, double> collectionByBranch;
  final Map<String, int> statusCount;
  final Map<String, double> branchSales, categorySales;

  const DashboardStats({
    required this.sales,
    required this.purchases,
    required this.collected,
    required this.customerOutstanding,
    required this.supplierOutstanding,
    required this.advance,
    required this.invoices,
    required this.lowStock,
    required this.salesByMonth,
    required this.purchasesByMonth,
    required this.collectionByDay,
    required this.collectionByBranch,
    required this.statusCount,
    required this.branchSales,
    required this.categorySales,
  });

  factory DashboardStats.from(ReportDataSet d) {
    final live = d.invoices.where((i) => !i.cancelled).toList();
    final liveNos = live.map((i) => i.no).toSet();

    Map<DateTime, double> sorted(Map<DateTime, double> m) {
      final keys = m.keys.toList()..sort();
      return {for (final k in keys) k: m[k]!};
    }

    final salesM = <DateTime, double>{};
    for (final i in live) {
      salesM[_month(i.date)] = (salesM[_month(i.date)] ?? 0) + i.total;
    }
    final purM = <DateTime, double>{};
    for (final p in d.purchases) {
      purM[_month(p.date)] = (purM[_month(p.date)] ?? 0) + p.total;
    }
    final colD = <DateTime, double>{};
    for (final p in d.payments) {
      colD[p.date] = (colD[p.date] ?? 0) + p.amount;
    }
    final colB = <String, double>{};
    for (final p in d.payments) {
      colB[p.branch] = (colB[p.branch] ?? 0) + p.amount;
    }
    final status = <String, int>{'Paid': 0, 'Partially Paid': 0, 'Pending': 0};
    for (final i in live) {
      final k = i.status == 'Partial' ? 'Partially Paid' : i.status;
      status[k] = (status[k] ?? 0) + 1;
    }
    final branch = <String, double>{};
    for (final i in live) {
      branch[i.branch] = (branch[i.branch] ?? 0) + i.total;
    }
    final cat = <String, double>{};
    for (final l in d.lines.where((l) => liveNos.contains(l.invoiceNo))) {
      cat[l.category] = (cat[l.category] ?? 0) + l.taxable + l.tax;
    }
    final catSorted = Map.fromEntries(
        cat.entries.toList()..sort((a, b) => b.value.compareTo(a.value)));

    double sum<T>(Iterable<T> it, num Function(T) f) =>
        it.fold<double>(0, (s, e) => s + f(e));

    return DashboardStats(
      sales: sum(live, (i) => i.total),
      purchases: sum(d.purchases, (p) => p.total),
      collected: sum(d.payments, (p) => p.amount),
      customerOutstanding: sum(live, (i) => i.pending),
      supplierOutstanding: sum(d.purchases, (p) => p.pending),
      advance: sum(d.advances, (a) => a.advance),
      invoices: live.length,
      lowStock: d.stock.where((s) => s.low).length,
      salesByMonth: sorted(salesM),
      purchasesByMonth: sorted(purM),
      collectionByDay: sorted(colD),
      collectionByBranch: colB,
      statusCount: status,
      branchSales: branch,
      categorySales: catSorted,
    );
  }

  /// Percent change against the previous period, or null when it has no data.
  static double? change(double cur, double prev) =>
      prev > 0 ? (cur - prev) / prev * 100 : null;
}
