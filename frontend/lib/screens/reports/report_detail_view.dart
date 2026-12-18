import 'package:flutter/material.dart';

import 'report_exporter.dart';
import 'report_format.dart';
import '../../models/reports/report_models.dart';
import '../../repositories/reports/report_repository.dart';
import 'report_theme.dart';

/// One report: header, filters, summary, sortable and paged table, and the
/// three actions (Excel, PDF, Share) which always use the rows on screen.
class ReportDetailView extends StatefulWidget {
  const ReportDetailView({
    super.key,
    required this.def,
    required this.repository,
    required this.role,
    required this.branch,
    required this.start,
    required this.end,
    required this.onBack,
    required this.branchLabel,
    required this.allBranches,
    required this.canSwitchScope,
    required this.onScopeChanged,
  });

  final ReportDef def;
  final ReportRepository repository;
  final ReportRole role;
  final String branch;
  final DateTime start;
  final DateTime end;
  final VoidCallback onBack;

  /// Branch picked in the app header (shown on the scope switch).
  final String branchLabel;
  final bool allBranches;
  final bool canSwitchScope;
  final ValueChanged<bool> onScopeChanged;

  @override
  State<ReportDetailView> createState() => _ReportDetailViewState();
}

class _ReportDetailViewState extends State<ReportDetailView> {
  static const _pageSizes = [10, 25, 50, 100];

  late String _branch;
  late DateTime _start;
  late DateTime _end;
  String _search = '';
  String _filter = 'All';
  String _filter2 = 'All';
  int? _sortCol;
  bool _asc = true;
  int _page = 0;
  int _pageSize = 10;

  bool _loading = true;
  Object? _error;
  bool _unavailable = false;
  ReportTable? _table;
  DateTime? _loadedAt;
  bool _exporting = false;
  int _req = 0;


  @override
  void initState() {
    super.initState();
    _branch = widget.branch;
    _start = widget.start;
    _end = widget.end;
    _load();
  }

  @override
  void didUpdateWidget(covariant ReportDetailView old) {
    super.didUpdateWidget(old);
    if (old.branch != widget.branch) {
      _branch = widget.branch;
      _load();
    }
  }

  Future<void> _load() async {
    final id = ++_req;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await widget.repository
          .load(ReportQuery(branch: _branch, start: _start, end: _end));
      if (!mounted || id != _req) return;
      final unavailable = widget.def.needsProduction && !data.hasProduction;
      setState(() {
        _unavailable = unavailable;
        _table = unavailable ? null : widget.def.build(data);
        _loadedAt = DateTime.now();
        _page = 0;
        _loading = false;
        if (!_filterOptions(_table?.filterCol).contains(_filter)) _filter = 'All';
        if (!_filterOptions(_table?.filterCol2).contains(_filter2)) _filter2 = 'All';
      });
    } catch (e) {
      if (!mounted || id != _req) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  // ------------------------------------------------------------ data

  List<String> _filterOptions(int? col) {
    final t = _table;
    if (t == null || col == null) return const ['All'];
    final values = t.rows.map((r) => r[col].toString()).toSet().toList()..sort();
    return ['All', ...values];
  }

  int _cmp(Object a, Object b) {
    if (a is num && b is num) return a.compareTo(b);
    if (a is DateTime && b is DateTime) return a.compareTo(b);
    return a.toString().toLowerCase().compareTo(b.toString().toLowerCase());
  }

  /// Rows after the filter, search and sort (all pages).
  List<List<Object>> _visible() {
    final t = _table!;
    var rows = t.rows;
    if (t.filterCol != null && _filter != 'All') {
      rows = rows.where((r) => r[t.filterCol!].toString() == _filter).toList();
    }
    if (t.filterCol2 != null && _filter2 != 'All') {
      rows = rows.where((r) => r[t.filterCol2!].toString() == _filter2).toList();
    }
    final q = _search.trim().toLowerCase();
    if (q.isNotEmpty) {
      rows = rows.where((r) => r.any((c) => fmtCell(c).toLowerCase().contains(q))).toList();
    }
    if (_sortCol != null) {
      final c = _sortCol!;
      rows = [...rows]..sort((a, b) => _asc ? _cmp(a[c], b[c]) : _cmp(b[c], a[c]));
    }
    return rows;
  }

  double _total(List<List<Object>> rows, int c) =>
      rows.fold<double>(0, (s, r) => s + (r[c] is num ? (r[c] as num).toDouble() : 0));

  String _fmtTotal(ReportTable t, int c, double v) =>
      t.moneyCols.contains(c)
          ? fmtMoney(v)
          : (v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1));

  List<MapEntry<String, String>> _summary(ReportTable t, List<List<Object>> rows) => [
        MapEntry('Records', '${rows.length}'),
        for (final c in t.sumCols.take(4))
          MapEntry(t.headers[c], _fmtTotal(t, c, _total(rows, c))),
      ];

  ReportExportData _exportData(ReportTable t, List<List<Object>> rows) {
    final notes = <String>[
      if (_filter != 'All') '${widget.def.filterLabel ?? 'Filter'}: $_filter',
      if (_filter2 != 'All') '${widget.def.filterLabel2 ?? 'Filter'}: $_filter2',
      if (_search.trim().isNotEmpty) 'Search: ${_search.trim()}',
    ];
    return ReportExportData(
      title: widget.def.title,
      branch: _branch,
      rangeLabel: '${fmtDate(_start)} to ${fmtDate(_end)}',
      rangeEnd: _end,
      generatedAt: DateTime.now(),
      headers: t.headers,
      rows: rows,
      moneyCols: t.moneyCols,
      qtyCols: t.qtyCols,
      summary: _summary(t, rows),
      filterNote: notes.join('   '),
    );
  }

  // ------------------------------------------------------------ actions

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _export(ExportKind kind, {required bool share}) async {
    final t = _table;
    if (t == null || _exporting) return;
    final rows = _visible();
    if (rows.isEmpty) {
      _toast('No records to export for these filters.');
      return;
    }
    setState(() => _exporting = true);
    try {
      final name = await ReportExporter.run(_exportData(t, rows), kind, share: share);
      if (!share) _toast('Saved $name');
    } catch (e) {
      _toast('Export failed: $e');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _chooseShare() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Share report as',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.table_view_outlined, color: RT.navy),
              title: const Text('Excel (.xlsx)'),
              subtitle: const Text('WhatsApp, email and other apps'),
              onTap: () {
                Navigator.pop(ctx);
                _export(ExportKind.excel, share: true);
              },
            ),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_outlined, color: RT.navy),
              title: const Text('PDF'),
              subtitle: const Text('WhatsApp, email and other apps'),
              onTap: () {
                Navigator.pop(ctx);
                _export(ExportKind.pdf, share: true);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDate({required bool isStart}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? _start : _end,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _start = dateOnly(picked);
        if (_start.isAfter(_end)) _end = _start;
      } else {
        _end = dateOnly(picked);
        if (_end.isBefore(_start)) _start = _end;
      }
    });
    _load();
  }

  void _resetFilters() {
    setState(() {
      _search = '';
      _filter = 'All';
      _filter2 = 'All';
      _sortCol = null;
      _page = 0;
    });
  }

  // ------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _header(),
        const SizedBox(height: 16),
        _filterBar(),
        const SizedBox(height: 16),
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
            title: 'Could not load this report',
            subtitle: '$_error',
            action: FilledButton(onPressed: _load, child: const Text('Try again')),
          )
        else if (_unavailable)
          const StateMessage(
            icon: Icons.precision_manufacturing_outlined,
            title: 'Production data is not available yet',
            subtitle: 'This report appears once production entries are recorded.',
          )
        else
          ..._content(),
      ],
    );
  }

  List<Widget> _content() {
    final t = _table!;
    final rows = _visible();
    if (rows.isEmpty) {
      return [
        StateMessage(
          icon: Icons.search_off,
          title: 'No records found',
          subtitle: 'Try another branch, date range, search word or filter.',
          action: OutlinedButton(onPressed: _resetFilters, child: const Text('Clear search and filter')),
        ),
      ];
    }
    final pages = (rows.length / _pageSize).ceil();
    final page = _page.clamp(0, pages - 1);
    final from = page * _pageSize;
    final to = (from + _pageSize).clamp(0, rows.length);
    final strip = _branchStrip(t, rows);
    return [
      _summaryCards(t, rows),
      const SizedBox(height: 16),
      if (strip != null) ...[strip, const SizedBox(height: 16)],
      _tableCard(t, rows, rows.sublist(from, to)),
      const SizedBox(height: 10),
      _pager(rows.length, from, to, page, pages),
    ];
  }


  /// For "All Branches": the same report split branch by branch, so the owner
  /// sees the overall number and each branch's part without opening 3 reports.
  Widget? _branchStrip(ReportTable t, List<List<Object>> rows) {
    if (_branch != kAllBranches) return null;
    final bi = t.headers.indexOf('Branch');
    if (bi <= 0 || t.sumCols.isEmpty) return null; // branch reports already list branches
    final money = t.moneyCols.toList()..sort();
    var vc = money.isNotEmpty ? money.last : t.sumCols.first;
    for (final name in const ['Total', 'Amount', 'Total Sales', 'Pending', 'Outstanding', 'Value']) {
      final i = t.headers.indexOf(name);
      if (i >= 0 && t.sumCols.contains(i)) {
        vc = i;
        break;
      }
    }
    final sums = <String, double>{};
    for (final r in rows) {
      final b = r[bi].toString();
      sums[b] = (sums[b] ?? 0) + (r[vc] is num ? (r[vc] as num).toDouble() : 0);
    }
    if (sums.length < 2) return null;
    final total = sums.values.fold<double>(0, (a, b) => a + b);
    final list = sums.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    String f(double v) => _fmtTotal(t, vc, v);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: RT.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${t.headers[vc]} by branch  (overall ${f(total)})',
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: RT.text)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final e in list)
                Container(
                  constraints: const BoxConstraints(minWidth: 150),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                      color: RT.navySoft, borderRadius: BorderRadius.circular(10)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(e.key,
                          style: const TextStyle(fontSize: 11.5, color: RT.textSub)),
                      Text(f(e.value),
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w800, color: RT.navy)),
                      Text(
                          total > 0 ? '${(e.value / total * 100).toStringAsFixed(0)}% of total' : '',
                          style: const TextStyle(fontSize: 11, color: RT.textSub)),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _header() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Back to reports',
                  onPressed: widget.onBack,
                  icon: const Icon(Icons.arrow_back, color: RT.navy),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.def.title,
                          style: const TextStyle(
                              fontSize: 24, fontWeight: FontWeight.w800, color: RT.navy)),
                      Text(widget.def.description,
                          style: const TextStyle(color: RT.textSub, fontSize: 13)),
                    ],
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: _exporting ? null : () => _export(ExportKind.excel, share: false),
                  icon: const Icon(Icons.table_view_outlined, size: 18),
                  label: const Text('Export Excel'),
                  style: FilledButton.styleFrom(backgroundColor: RT.navy),
                ),
                OutlinedButton.icon(
                  onPressed: _exporting ? null : () => _export(ExportKind.pdf, share: false),
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                  label: const Text('Export PDF'),
                ),
                OutlinedButton.icon(
                  onPressed: _exporting ? null : _chooseShare,
                  icon: _exporting
                      ? const SizedBox(
                          height: 14, width: 14, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.ios_share, size: 18),
                  label: const Text('Share'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            _chip(Icons.store_mall_directory_outlined,
                _branch == kAllBranches ? 'All Branches' : _branch),
            _chip(Icons.date_range, '${fmtDate(_start)} to ${fmtDate(_end)}'),
            _chip(Icons.update, _loadedAt == null ? 'Updating...' : 'Updated ${fmtDateTime(_loadedAt!)}'),
          ],
        ),
      ],
    );
  }

  Widget _chip(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: RT.navySoft, borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: RT.navy),
          const SizedBox(width: 6),
          Text(text, style: const TextStyle(fontSize: 12, color: RT.navy, fontWeight: FontWeight.w600)),
        ]),
      );

  Widget _filterBar() {
    final opts = _filterOptions(_table?.filterCol);
    final opts2 = _filterOptions(_table?.filterCol2);
    final t = _table;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: RT.card(),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (widget.canSwitchScope)
            ScopeToggle(
              branchLabel: widget.branchLabel,
              allBranches: widget.allBranches,
              onChanged: widget.onScopeChanged,
            ),
          _dateButton('Start date', _start, () => _pickDate(isStart: true)),
          _dateButton('End date', _end, () => _pickDate(isStart: false)),
          SizedBox(
            width: 230,
            child: TextField(
              onChanged: (v) => setState(() {
                _search = v;
                _page = 0;
              }),
              decoration: RT.input('Search in this report', icon: Icons.search),
            ),
          ),
          if (t != null && t.filterCol != null && opts.length > 1)
            LabeledDropdown(
              label: widget.def.filterLabel ?? 'Filter',
              width: 190,
              value: _filter,
              items: opts,
              onChanged: (v) => setState(() {
                _filter = v;
                _page = 0;
              }),
            ),
          if (t != null && t.filterCol2 != null && opts2.length > 1)
            LabeledDropdown(
              label: widget.def.filterLabel2 ?? 'Filter',
              width: 190,
              value: _filter2,
              items: opts2,
              onChanged: (v) => setState(() {
                _filter2 = v;
                _page = 0;
              }),
            ),
        ],
      ),
    );
  }

  Widget _dateButton(String label, DateTime d, VoidCallback onTap) => SizedBox(
        width: 160,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: InputDecorator(
            decoration: RT.input(label, icon: Icons.calendar_today_outlined),
            child: Text(fmtDate(d), style: const TextStyle(fontSize: 14)),
          ),
        ),
      );

  Widget _summaryCards(ReportTable t, List<List<Object>> rows) {
    final items = _summary(t, rows);
    return LayoutBuilder(builder: (context, c) {
      final cols = kpiColumns(c.maxWidth, items.length, minWidth: 170);
      final w = (c.maxWidth - (cols - 1) * 12) / cols;
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (var i = 0; i < items.length; i++)
            SizedBox(
              width: w,
              child: KpiCard(
                title: items[i].key,
                value: items[i].value,
                icon: i == 0 ? Icons.list_alt_outlined : Icons.currency_rupee,
                color: RT.palette[i % RT.palette.length],
              ),
            ),
        ],
      );
    });
  }

  Widget _cell(ReportTable t, int c, Object v) {
    if (t.statusCol == c) return StatusBadge(v.toString());
    if (t.moneyCols.contains(c) && v is num) {
      return Text(fmtMoney(v, decimals: 2), style: const TextStyle(fontWeight: FontWeight.w600));
    }
    return Text(fmtCell(v));
  }

  Widget _tableCard(ReportTable t, List<List<Object>> all, List<List<Object>> pageRows) {
    final sum = t.sumCols.toSet();
    final dataRows = <DataRow>[
      for (final r in pageRows)
        DataRow(cells: [for (var c = 0; c < r.length; c++) DataCell(_cell(t, c, r[c]))]),
      if (sum.isNotEmpty)
        DataRow(
          color: WidgetStateProperty.all(RT.navySoft),
          cells: [
            for (var c = 0; c < t.headers.length; c++)
              DataCell(Text(
                c == 0 ? 'Total (${all.length})' : (sum.contains(c) ? _fmtTotal(t, c, _total(all, c)) : ''),
                style: const TextStyle(fontWeight: FontWeight.w800, color: RT.navy),
              )),
          ],
        ),
    ];
    return Container(
      width: double.infinity,
      decoration: RT.card(),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: LayoutBuilder(
          builder: (context, c) => SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: c.maxWidth),
              child: DataTable(
                sortColumnIndex: _sortCol,
                sortAscending: _asc,
                columnSpacing: 26,
                headingRowHeight: 48,
                dataRowMinHeight: 46,
                dataRowMaxHeight: 54,
                headingRowColor: WidgetStateProperty.all(RT.surface),
                columns: [
                  for (var i = 0; i < t.headers.length; i++)
                    DataColumn(
                      numeric: sum.contains(i),
                      onSort: (col, asc) => setState(() {
                        _sortCol = col;
                        _asc = asc;
                        _page = 0;
                      }),
                      label: Text(t.headers[i],
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 12.5, color: RT.textSub)),
                    ),
                ],
                rows: dataRows,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pager(int total, int from, int to, int page, int pages) {
    return Wrap(
      spacing: 14,
      runSpacing: 8,
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        const Text('Rows per page', style: TextStyle(color: RT.textSub, fontSize: 12.5)),
        DropdownButtonHideUnderline(
          child: DropdownButton<int>(
            value: _pageSize,
            isDense: true,
            items: [for (final s in _pageSizes) DropdownMenuItem(value: s, child: Text('$s'))],
            onChanged: (v) => setState(() {
              _pageSize = v ?? 10;
              _page = 0;
            }),
          ),
        ),
        Text('${from + 1}-$to of $total', style: const TextStyle(fontSize: 12.5)),
        IconButton(
          tooltip: 'Previous page',
          onPressed: page > 0 ? () => setState(() => _page = page - 1) : null,
          icon: const Icon(Icons.chevron_left),
        ),
        IconButton(
          tooltip: 'Next page',
          onPressed: page < pages - 1 ? () => setState(() => _page = page + 1) : null,
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }
}
