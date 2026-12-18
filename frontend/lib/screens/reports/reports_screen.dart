import 'package:flutter/material.dart';

import 'report_catalog.dart';
import 'report_charts.dart';
import 'report_detail_view.dart';
import 'report_exporter.dart';
import 'report_format.dart';
import '../../models/reports/report_models.dart';
import '../../repositories/reports/report_repository.dart';
import 'report_stats.dart';
import 'report_theme.dart';

/// Reports & Analytics dashboard.
///
/// [branches] and [branch] come from the app (the branch picked in the top
/// header), so Reports has no branch dropdown of its own. Owner and Auditor
/// get a "This branch | All Branches" switch. Pass your own [repository] when
/// the backend is ready.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({
    super.key,
    this.repository,
    this.role = ReportRole.owner,
    this.branches = kBranchNames,
    this.branch,
  });

  final ReportRepository? repository;
  final ReportRole role;
  final List<String> branches;
  final String? branch;

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _CardSpec {
  final String title, value, note;
  final IconData icon;
  final Color color;
  final double? change;
  const _CardSpec(this.title, this.value, this.icon, this.color, this.note, {this.change});
}

class _ReportsScreenState extends State<ReportsScreen> {
  static const _presets = [
    'Today', 'This Week', 'This Month', 'Last 30 Days', 'Last 90 Days', 'This Year', 'Custom',
  ];
  static const _defaultPreset = 'Last 90 Days';

  static const _tabNames = <ReportCategory, String>{
    ReportCategory.sales: 'Sales',
    ReportCategory.purchase: 'Purchase',
    ReportCategory.payment: 'Payment',
    ReportCategory.inventory: 'Stock',
    ReportCategory.production: 'Production',
    ReportCategory.gst: 'GST',
    ReportCategory.branch: 'Overall',
    ReportCategory.management: 'Control',
    ReportCategory.additional: 'More',
  };

  late final ReportRepository _repo =
      widget.repository ?? SampleReportRepository(branches: widget.branches);

  bool _allBranches = false;
  String _preset = _defaultPreset;
  late DateTime _start;
  late DateTime _end;
  String _search = '';
  ReportCategory? _tab;

  bool _loading = true;
  Object? _error;
  ReportDataSet? _data;
  DashboardStats? _stats;
  DashboardStats? _prev;
  int _req = 0;
  bool _exporting = false;
  ReportDef? _open;

  bool get _staff => widget.role == ReportRole.billingStaff;
  bool get _canSeePurchases => !_staff;
  bool get _canSeeStock =>
      widget.role == ReportRole.owner || widget.role == ReportRole.branchManager;
  bool get _canSwitchScope =>
      (widget.role == ReportRole.owner || widget.role == ReportRole.auditor) &&
      widget.branches.length > 1;

  String get _headerBranch =>
      widget.branch ?? (widget.branches.isEmpty ? 'Main Branch' : widget.branches.first);
  String get _branch => (_allBranches && _canSwitchScope) ? kAllBranches : _headerBranch;

  @override
  void initState() {
    super.initState();
    _applyPreset(_preset);
    _load();
  }

  @override
  void didUpdateWidget(covariant ReportsScreen old) {
    super.didUpdateWidget(old);
    if (old.branch != widget.branch) _load();
  }

  // ------------------------------------------------------------ filters

  void _applyPreset(String p) {
    final t = dateOnly(DateTime.now());
    _preset = p;
    _end = t;
    switch (p) {
      case 'Today':
        _start = t;
      case 'This Week':
        _start = DateTime(t.year, t.month, t.day - (t.weekday - 1));
      case 'This Month':
        _start = DateTime(t.year, t.month);
      case 'Last 30 Days':
        _start = DateTime(t.year, t.month, t.day - 29);
      case 'Last 90 Days':
        _start = DateTime(t.year, t.month, t.day - 89);
      case 'This Year':
        _start = DateTime(t.year);
      default:
        break; // Custom keeps the current dates
    }
  }

  Future<void> _onPreset(String p) async {
    if (p == 'Custom') {
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: DateTime(2100),
        initialDateRange: DateTimeRange(start: _start, end: _end),
      );
      if (picked == null) return;
      setState(() {
        _preset = 'Custom';
        _start = dateOnly(picked.start);
        _end = dateOnly(picked.end);
      });
    } else {
      setState(() => _applyPreset(p));
    }
    _load();
  }

  void _setScope(bool all) {
    setState(() => _allBranches = all);
    _load();
  }

  ReportQuery get _query => ReportQuery(branch: _branch, start: _start, end: _end);

  Future<void> _load() async {
    final id = ++_req;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final cur = await _repo.load(_query);
      final prev = await _repo.load(_query.previous());
      if (!mounted || id != _req) return;
      setState(() {
        _data = cur;
        _stats = DashboardStats.from(cur);
        _prev = DashboardStats.from(prev);
        _loading = false;
      });
    } catch (e) {
      if (!mounted || id != _req) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  // ------------------------------------------------------------ cards (6)

  List<_CardSpec> _cards() {
    final s = _stats!;
    final p = _prev!;
    final d = _data!;
    final pendingInvoices =
        d.invoices.where((i) => !i.cancelled && i.pending > 0.5).length;
    return [
      _CardSpec('Total Sales', fmtMoney(s.sales), Icons.point_of_sale_outlined, RT.blue,
          '${s.invoices} invoices',
          change: DashboardStats.change(s.sales, p.sales)),
      if (_canSeePurchases)
        _CardSpec('Total Purchases', fmtMoney(s.purchases), Icons.shopping_cart_outlined,
            RT.purple, '',
            change: DashboardStats.change(s.purchases, p.purchases)),
      _CardSpec('Payment Received', fmtMoney(s.collected), Icons.payments_outlined, RT.green,
          'Advance held ${fmtMoney(s.advance)}',
          change: DashboardStats.change(s.collected, p.collected)),
      _CardSpec('Customer Outstanding', fmtMoney(s.customerOutstanding),
          Icons.account_balance_wallet_outlined, RT.orange, '$pendingInvoices invoices pending'),
      if (_canSeePurchases)
        _CardSpec('Supplier Outstanding', fmtMoney(s.supplierOutstanding),
            Icons.local_shipping_outlined, RT.teal,
            '${d.purchases.where((x) => x.pending > 0.5).length} bills pending'),
      if (_canSeeStock)
        _CardSpec('Low Stock Items', '${s.lowStock}', Icons.warning_amber_outlined, RT.red,
            'At or below minimum'),
    ];
  }

  // ------------------------------------------------------------ exports

  Future<void> _run(ReportExportData data, ExportKind kind, {required bool share}) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final name = await ReportExporter.run(data, kind, share: share);
      if (!share) _toast('Saved $name');
    } catch (e) {
      _toast('Export failed: $e');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportSummary(ExportKind kind, {required bool share}) async {
    if (_stats == null) return;
    await _run(
      ReportExportData(
        title: 'Business Summary',
        branch: _branch,
        rangeLabel: '${fmtDate(_start)} to ${fmtDate(_end)}',
        rangeEnd: _end,
        generatedAt: DateTime.now(),
        headers: const ['Metric', 'Value'],
        rows: [for (final c in _cards()) <Object>[c.title, c.value]],
      ),
      kind,
      share: share,
    );
  }

  Future<void> _quick(String id, String title, {String? type}) async {
    final data = _data;
    if (data == null) {
      _toast('Please wait, data is loading.');
      return;
    }
    final t = reportById(id).build(data);
    var rows = t.rows;
    if (type != null && t.filterCol != null) {
      rows = rows.where((r) => r[t.filterCol!].toString() == type).toList();
    }
    if (rows.isEmpty) {
      _toast('No records for the selected branch and dates.');
      return;
    }
    await _run(
      ReportExportData(
        title: title,
        branch: _branch,
        rangeLabel: '${fmtDate(_start)} to ${fmtDate(_end)}',
        rangeEnd: _end,
        generatedAt: DateTime.now(),
        headers: t.headers,
        rows: rows,
        moneyCols: t.moneyCols,
        qtyCols: t.qtyCols,
      ),
      ExportKind.excel,
      share: false,
    );
  }

  // ------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final pad = w < 700 ? 14.0 : 28.0;
    return ColoredBox(
      color: Colors.white,
      child: SingleChildScrollView(
        padding: EdgeInsets.all(pad),
        child: _open != null
            ? ReportDetailView(
                key: ValueKey(_open!.id),
                def: _open!,
                repository: _repo,
                role: widget.role,
                branch: _branch,
                start: _start,
                end: _end,
                onBack: () => setState(() => _open = null),
                branchLabel: _headerBranch,
                allBranches: _allBranches,
                canSwitchScope: _canSwitchScope,
                onScopeChanged: _setScope,
              )
            : _dashboard(),
      ),
    );
  }

  Widget _dashboard() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _header(),
        const SizedBox(height: 12),
        if (_repo.isSample) ...[_sampleBanner(), const SizedBox(height: 12)],
        _quickDownloads(),
        const SizedBox(height: 18),
        if (_loading)
          Container(
            height: 260,
            width: double.infinity,
            decoration: RT.card(),
            child: const Center(child: CircularProgressIndicator()),
          )
        else if (_error != null)
          StateMessage(
            icon: Icons.error_outline,
            title: 'Could not load reports',
            subtitle: '$_error',
            action: FilledButton(onPressed: _load, child: const Text('Try again')),
          )
        else ...[
          _summaryGrid(),
          const SizedBox(height: 16),
          _charts(),
        ],
        const SizedBox(height: 24),
        _reportsSection(),
      ],
    );
  }

  Widget _header() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Reports & Analytics',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: RT.navy)),
        const SizedBox(height: 2),
        const Text('Monitor your business performance and financial activities.',
            style: TextStyle(color: RT.textSub, fontSize: 13.5)),
        const SizedBox(height: 14),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (_canSwitchScope)
              ScopeToggle(
                branchLabel: _headerBranch,
                allBranches: _allBranches,
                onChanged: _setScope,
              )
            else
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                decoration:
                    BoxDecoration(color: RT.navySoft, borderRadius: BorderRadius.circular(10)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.store_mall_directory_outlined, size: 16, color: RT.navy),
                  const SizedBox(width: 6),
                  Text(_headerBranch,
                      style: const TextStyle(
                          color: RT.navy, fontWeight: FontWeight.w600, fontSize: 13)),
                ]),
              ),
            LabeledDropdown(
              label: 'Date range',
              width: 170,
              value: _preset,
              items: _presets,
              onChanged: _onPreset,
            ),
            Text('${fmtDate(_start)} to ${fmtDate(_end)}',
                style: const TextStyle(
                    color: RT.textSub, fontWeight: FontWeight.w600, fontSize: 12.5)),
            SizedBox(
              width: 230,
              child: TextField(
                onChanged: (v) => setState(() => _search = v),
                decoration: RT.input('Search reports', icon: Icons.search),
              ),
            ),
            PopupMenuButton<String>(
              enabled: !_exporting && _stats != null,
              tooltip: 'Export business summary',
              onSelected: (v) {
                switch (v) {
                  case 'xlsx':
                    _exportSummary(ExportKind.excel, share: false);
                  case 'pdf':
                    _exportSummary(ExportKind.pdf, share: false);
                  case 'share_xlsx':
                    _exportSummary(ExportKind.excel, share: true);
                  default:
                    _exportSummary(ExportKind.pdf, share: true);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'xlsx', child: Text('Export summary as Excel')),
                PopupMenuItem(value: 'pdf', child: Text('Export summary as PDF')),
                PopupMenuItem(value: 'share_xlsx', child: Text('Share summary (Excel)')),
                PopupMenuItem(value: 'share_pdf', child: Text('Share summary (PDF)')),
              ],
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration:
                    BoxDecoration(color: RT.navy, borderRadius: BorderRadius.circular(10)),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.download_outlined, color: Colors.white, size: 18),
                  SizedBox(width: 6),
                  Text('Export',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                  Icon(Icons.arrow_drop_down, color: Colors.white),
                ]),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _sampleBanner() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF7E6),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFF3D9A4)),
        ),
        child: const Row(children: [
          Icon(Icons.info_outline, size: 16, color: RT.warning),
          SizedBox(width: 8),
          Expanded(
            child: Text('Demo data. Real figures appear once the backend is connected.',
                style: TextStyle(fontSize: 12, color: RT.text)),
          ),
        ]),
      );

  Widget _quickDownloads() {
    final role = widget.role;
    final tiles = <Widget>[
      if (reportById('monthly_tracking').allowedFor(role))
        _quickTile('Monthly Tracking', Icons.calendar_month_outlined,
            () => _quick('monthly_tracking', 'Monthly Tracking')),
      if (reportById('customers_list').allowedFor(role)) ...[
        _quickTile('Customers + Dealers', Icons.groups_outlined,
            () => _quick('customers_list', 'Customers and Dealers')),
        _quickTile('Customers only', Icons.person_outline,
            () => _quick('customers_list', 'Customers', type: 'Customer')),
        _quickTile('Dealers only', Icons.storefront_outlined,
            () => _quick('customers_list', 'Dealers', type: 'Dealer')),
      ],
    ];
    if (tiles.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        const Text('Quick Excel:',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: RT.textSub)),
        ...tiles,
      ],
    );
  }

  Widget _quickTile(String label, IconData icon, VoidCallback onTap) => ActionChip(
        avatar: Icon(icon, size: 16, color: RT.navy),
        label: Text(label, style: const TextStyle(fontSize: 12.5)),
        backgroundColor: RT.navySoft,
        side: BorderSide.none,
        visualDensity: VisualDensity.compact,
        onPressed: _exporting ? null : onTap,
      );

  // ------------------------------------------------------------ summary + charts

  Widget _summaryGrid() {
    final cards = _cards();
    return LayoutBuilder(builder: (context, c) {
      final cols = kpiColumns(c.maxWidth, cards.length);
      final w = (c.maxWidth - (cols - 1) * 12) / cols;
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final k in cards)
            SizedBox(
              width: w,
              child: KpiCard(
                title: k.title,
                value: k.value,
                icon: k.icon,
                color: k.color,
                note: k.note,
                change: k.change,
              ),
            ),
        ],
      );
    });
  }

  /// Monthly Sales vs Purchase full width, then two pairs side by side.
  Widget _charts() {
    final s = _stats!;
    return LayoutBuilder(builder: (context, c) {
      final two = c.maxWidth >= 760;
      Widget pair(Widget a, Widget b) => two
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: a),
                const SizedBox(width: 14),
                Expanded(child: b),
              ],
            )
          : Column(children: [a, const SizedBox(height: 14), b]);
      return Column(
        children: [
          SalesVsPurchaseChart(stats: s, showPurchases: _canSeePurchases),
          const SizedBox(height: 14),
          pair(StatusPieChart(stats: s), BranchSalesChart(stats: s)),
          const SizedBox(height: 14),
          pair(CollectionChart(stats: s), CategorySalesChart(stats: s)),
        ],
      );
    });
  }

  // ------------------------------------------------------------ reports (tabs)

  Widget _reportsSection() {
    final all = reportsFor(widget.role, hasProduction: _data?.hasProduction ?? false);
    final cats = [
      for (final c in ReportCategory.values)
        if (all.any((r) => r.category == c)) c,
    ];
    final q = _search.trim().toLowerCase();
    final searching = q.isNotEmpty;
    final active = (_tab != null && cats.contains(_tab))
        ? _tab
        : (cats.isEmpty ? null : cats.first);
    final list = searching
        ? all
            .where((r) =>
                r.title.toLowerCase().contains(q) || r.description.toLowerCase().contains(q))
            .toList()
        : all.where((r) => r.category == active).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(searching ? 'Search results (${list.length})' : 'Reports',
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: RT.navy)),
        const SizedBox(height: 10),
        if (!searching)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final c in cats)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(
                          '${_tabNames[c]} (${all.where((r) => r.category == c).length})'),
                      selected: c == active,
                      selectedColor: RT.navySoft,
                      onSelected: (_) => setState(() => _tab = c),
                    ),
                  ),
              ],
            ),
          ),
        if (!searching && active != null) ...[
          const SizedBox(height: 6),
          Text(active.blurb, style: const TextStyle(fontSize: 12.5, color: RT.textSub)),
        ],
        const SizedBox(height: 12),
        if (list.isEmpty)
          StateMessage(
            icon: Icons.search_off,
            title: 'No report found',
            subtitle: searching
                ? 'Nothing matches "$_search". Try another word.'
                : 'No reports are available for your role.',
          )
        else
          LayoutBuilder(builder: (context, c) {
            final cols = c.maxWidth >= 1000 ? 3 : (c.maxWidth >= 640 ? 2 : 1);
            final w = (c.maxWidth - (cols - 1) * 12) / cols;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [for (final r in list) SizedBox(width: w, child: _reportCard(r))],
            );
          }),
      ],
    );
  }

  Widget _reportCard(ReportDef r) => InkWell(
        onTap: () => setState(() => _open = r),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: RT.card(),
          child: Row(children: [
            Container(
              height: 36,
              width: 36,
              decoration: BoxDecoration(
                  color: RT.categoryColor(r.category).withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(9)),
              child: Icon(RT.categoryIcon(r.category),
                  size: 18, color: RT.categoryColor(r.category)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(r.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 14, color: RT.text)),
                const SizedBox(height: 2),
                Text(r.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: RT.textSub)),
              ]),
            ),
            const Icon(Icons.chevron_right, color: RT.textSub),
          ]),
        ),
      );
}
