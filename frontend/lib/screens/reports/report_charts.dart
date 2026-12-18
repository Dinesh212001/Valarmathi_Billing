import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import 'report_format.dart';
import 'report_stats.dart';
import 'report_theme.dart';

/// Card wrapper used by every chart. Shows an empty state when there is no data.
class ChartCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool isEmpty;
  final Widget child;
  final double height;
  final Widget? trailing; // shown top right (total, legend)

  const ChartCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.isEmpty,
    required this.child,
    this.height = 170,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: RT.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontSize: 14.5, fontWeight: FontWeight.w700, color: RT.text)),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style: const TextStyle(fontSize: 12, color: RT.textSub)),
                  ],
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: height,
            child: isEmpty
                ? const Center(
                    child: Text('No data for the selected branch and dates',
                        style: TextStyle(color: RT.textSub)))
                : child,
          ),
        ],
      ),
    );
  }
}

/// Round axis maximum and step, so labels never overlap (1.5L / 1.5L bug).
({double max, double step}) _scale(Iterable<double> values) {
  var m = 0.0;
  for (final v in values) {
    if (v > m) m = v;
  }
  if (m <= 0) return (max: 1.0, step: 1.0);
  final raw = m / 4;
  final mag = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
  final n = raw / mag;
  final nice = n <= 1 ? 1.0 : (n <= 2 ? 2.0 : (n <= 2.5 ? 2.5 : (n <= 5 ? 5.0 : 10.0)));
  final step = nice * mag;
  return (max: (m / step).ceil() * step, step: step);
}

FlTitlesData _titles({
  required Widget Function(double) bottom,
  required double step,
  double bottomReserved = 26,
}) =>
    FlTitlesData(
      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      bottomTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: bottomReserved,
          getTitlesWidget: (value, meta) => bottom(value),
        ),
      ),
      leftTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: 46,
          interval: step,
          getTitlesWidget: (value, meta) => Text(fmtCompact(value),
              style: const TextStyle(fontSize: 10.5, color: RT.textSub)),
        ),
      ),
    );

FlGridData _gridFor(double step) => FlGridData(
      drawVerticalLine: false,
      horizontalInterval: step,
      getDrawingHorizontalLine: (v) => const FlLine(color: RT.border, strokeWidth: 1),
    );

BarTouchData _barTouch() => BarTouchData(
      touchTooltipData: BarTouchTooltipData(
        getTooltipColor: (group) => RT.navy,
        getTooltipItem: (group, groupIndex, rod, rodIndex) => BarTooltipItem(
          fmtMoney(rod.toY),
          const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12),
        ),
      ),
    );

Widget _label(String s) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(s, style: const TextStyle(fontSize: 10.5, color: RT.textSub)),
    );

Widget _total(String text) => Text(text,
    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: RT.text));

/// Monthly Sales vs Purchase (grouped bars): blue sales, orange purchase.
class SalesVsPurchaseChart extends StatelessWidget {
  final DashboardStats stats;
  final bool showPurchases;
  const SalesVsPurchaseChart({super.key, required this.stats, this.showPurchases = true});

  @override
  Widget build(BuildContext context) {
    final months = <DateTime>{
      ...stats.salesByMonth.keys,
      if (showPurchases) ...stats.purchasesByMonth.keys,
    }.toList()
      ..sort();
    final sc = _scale([
      ...stats.salesByMonth.values,
      if (showPurchases) ...stats.purchasesByMonth.values,
    ]);
    return ChartCard(
      title: showPurchases ? 'Monthly Sales vs Purchase' : 'Monthly Sales',
      subtitle: 'Month wise totals',
      isEmpty: months.isEmpty,
      height: 190,
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        const _Dot(RT.blue, 'Sales'),
        if (showPurchases) ...const [SizedBox(width: 14), _Dot(RT.orange, 'Purchase')],
      ]),
      child: BarChart(BarChartData(
        maxY: sc.max,
        alignment: BarChartAlignment.spaceAround,
        gridData: _gridFor(sc.step),
        borderData: FlBorderData(show: false),
        barTouchData: _barTouch(),
        titlesData: _titles(
          step: sc.step,
          bottom: (v) {
            final i = v.toInt();
            if (i < 0 || i >= months.length) return const SizedBox.shrink();
            return _label(kMonths[months[i].month - 1]);
          },
        ),
        barGroups: [
          for (var i = 0; i < months.length; i++)
            BarChartGroupData(x: i, barsSpace: 4, barRods: [
              BarChartRodData(
                  toY: stats.salesByMonth[months[i]] ?? 0,
                  color: RT.blue,
                  width: 16,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(4))),
              if (showPurchases)
                BarChartRodData(
                    toY: stats.purchasesByMonth[months[i]] ?? 0,
                    color: RT.orange,
                    width: 16,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(4))),
            ]),
        ],
      )),
    );
  }
}

/// Payment collection over time (green line). With several branches, each
/// branch's share sits under the chart.
class CollectionChart extends StatelessWidget {
  final DashboardStats stats;
  const CollectionChart({super.key, required this.stats});

  @override
  Widget build(BuildContext context) {
    final days = stats.collectionByDay.keys.toList();
    final spots = [
      for (var i = 0; i < days.length; i++)
        FlSpot(i.toDouble(), stats.collectionByDay[days[i]]!),
    ];
    final step = (days.length / 5).ceil().clamp(1, 1000);
    final sc = _scale(stats.collectionByDay.values);
    final branches = stats.collectionByBranch.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final total = stats.collectionByBranch.values.fold<double>(0, (s, v) => s + v);
    return ChartCard(
      title: 'Payment Collection',
      subtitle: branches.length > 1 ? '${branches.length} branches together' : 'Money received',
      isEmpty: days.isEmpty,
      height: 190,
      trailing: _total(fmtMoney(total)),
      child: Column(
        children: [
          Expanded(
            child: LineChart(LineChartData(
              minY: 0,
              maxY: sc.max,
              gridData: _gridFor(sc.step),
              borderData: FlBorderData(show: false),
              lineTouchData: LineTouchData(
                touchTooltipData: LineTouchTooltipData(
                  getTooltipColor: (spot) => RT.navy,
                  getTooltipItems: (spots) => [
                    for (final s in spots)
                      LineTooltipItem(
                        '${days[s.x.toInt()].day}/${days[s.x.toInt()].month}\n${fmtMoney(s.y)}',
                        const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12),
                      ),
                  ],
                ),
              ),
              titlesData: _titles(
                step: sc.step,
                bottom: (v) {
                  final i = v.toInt();
                  if (v != i.toDouble() || i < 0 || i >= days.length || i % step != 0) {
                    return const SizedBox.shrink();
                  }
                  return _label('${days[i].day}/${days[i].month}');
                },
              ),
              lineBarsData: [
                LineChartBarData(
                  spots: spots,
                  isCurved: true,
                  curveSmoothness: 0.2,
                  preventCurveOverShooting: true,
                  color: RT.green,
                  barWidth: 3,
                  dotData: const FlDotData(show: true),
                  belowBarData: BarAreaData(
                    show: true,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        RT.green.withValues(alpha: 0.28),
                        RT.green.withValues(alpha: 0.02),
                      ],
                    ),
                  ),
                ),
              ],
            )),
          ),
          if (branches.length > 1) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (var i = 0; i < branches.length; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                        color: RT.palette[i % RT.palette.length].withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6)),
                    child: Text(
                      '${branches[i].key.replaceAll(' Branch', '')}  ${fmtMoney(branches[i].value)}',
                      style: TextStyle(
                          fontSize: 11.5,
                          color: RT.palette[i % RT.palette.length],
                          fontWeight: FontWeight.w700),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Paid vs Partially Paid vs Pending invoices (donut). Status colours only.
class StatusPieChart extends StatelessWidget {
  final DashboardStats stats;
  const StatusPieChart({super.key, required this.stats});

  @override
  Widget build(BuildContext context) {
    final colors = {
      'Paid': RT.green,
      'Partially Paid': RT.orange,
      'Pending': RT.red,
    };
    final total = stats.statusCount.values.fold<int>(0, (s, v) => s + v);
    return ChartCard(
      title: 'Paid vs Partially Paid vs Pending',
      subtitle: 'Invoices by payment status',
      isEmpty: total == 0,
      height: 150,
      trailing: _total('$total'),
      child: Row(
        children: [
          Expanded(
            child: PieChart(PieChartData(
              sectionsSpace: 2,
              centerSpaceRadius: 34,
              sections: [
                for (final e in stats.statusCount.entries)
                  if (e.value > 0)
                    PieChartSectionData(
                      value: e.value.toDouble(),
                      color: colors[e.key] ?? RT.navy,
                      radius: 32,
                      title: '${(e.value / total * 100).round()}%',
                      titleStyle: const TextStyle(
                          color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                    ),
              ],
            )),
          ),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final e in stats.statusCount.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: _Dot(colors[e.key] ?? RT.navy, '${e.key}: ${e.value}'),
                ),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
    );
  }
}

/// Branch wise sales: one colour per branch.
class BranchSalesChart extends StatelessWidget {
  final DashboardStats stats;
  const BranchSalesChart({super.key, required this.stats});

  @override
  Widget build(BuildContext context) {
    final names = stats.branchSales.keys.toList();
    final sc = _scale(stats.branchSales.values);
    final total = stats.branchSales.values.fold<double>(0, (s, v) => s + v);
    return ChartCard(
      title: 'Branch-wise Sales',
      subtitle: 'Total sales of each branch',
      isEmpty: names.isEmpty,
      height: 150,
      trailing: _total(fmtMoney(total)),
      child: BarChart(BarChartData(
        maxY: sc.max,
        alignment: BarChartAlignment.spaceAround,
        gridData: _gridFor(sc.step),
        borderData: FlBorderData(show: false),
        barTouchData: _barTouch(),
        titlesData: _titles(
          step: sc.step,
          bottom: (v) {
            final i = v.toInt();
            if (i < 0 || i >= names.length) return const SizedBox.shrink();
            return _label(names[i].replaceAll(' Branch', ''));
          },
        ),
        barGroups: [
          for (var i = 0; i < names.length; i++)
            BarChartGroupData(x: i, barRods: [
              BarChartRodData(
                  toY: stats.branchSales[names[i]]!,
                  color: RT.palette[i % RT.palette.length],
                  width: 26,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(5))),
            ]),
        ],
      )),
    );
  }
}

/// Category wise furniture sales: one colour per category.
class CategorySalesChart extends StatelessWidget {
  final DashboardStats stats;
  const CategorySalesChart({super.key, required this.stats});

  @override
  Widget build(BuildContext context) {
    final entries = stats.categorySales.entries.toList();
    final top = entries.isEmpty ? 1.0 : entries.first.value;
    final total = entries.fold<double>(0, (s, e) => s + e.value);
    return ChartCard(
      title: 'Category-wise Furniture Sales',
      subtitle: 'Sofa, chair, table, bed, wardrobe',
      isEmpty: entries.isEmpty,
      height: 190,
      trailing: _total(fmtMoney(total)),
      child: ListView(
        children: [
          for (var i = 0; i < entries.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 92,
                    child: Text(entries[i].key,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5, color: RT.text)),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: LinearProgressIndicator(
                        value: top <= 0 ? 0 : entries[i].value / top,
                        minHeight: 12,
                        backgroundColor: RT.palette[i % RT.palette.length].withValues(alpha: 0.12),
                        valueColor: AlwaysStoppedAnimation<Color>(
                            RT.palette[i % RT.palette.length]),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 78,
                    child: Text(fmtMoney(entries[i].value),
                        textAlign: TextAlign.right,
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  final Color color;
  final String label;
  const _Dot(this.color, this.label);

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
      const SizedBox(width: 6),
      Text(label, style: const TextStyle(fontSize: 12, color: RT.text)),
    ]);
  }
}
