import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../models/reports/report_models.dart';

/// Colours and small helpers for the Reports module (follows the app blue + green theme).
class RT {
  static const Color navy = AppColors.primaryBlue;
  static const Color navySoft = AppColors.lightBlueBackground;
  static const Color accent = AppColors.brandGreen;
  static const Color sky = Color(0xFF7FB2E5); // light blue for second series

  // Chart and KPI palette (one colour per meaning, used consistently)
  static const Color blue = Color(0xFF0759A5);
  static const Color green = Color(0xFF2E9E6B);
  static const Color orange = Color(0xFFF59E0B);
  static const Color purple = Color(0xFF7C5CFC);
  static const Color teal = Color(0xFF14B8A6);
  static const Color red = Color(0xFFE5484D);
  static const List<Color> palette = [blue, green, orange, purple, teal, red];
  static const Color border = AppColors.border;
  static const Color surface = AppColors.background;
  static const Color text = AppColors.textPrimary;
  static const Color textSub = AppColors.textSecondary;
  static const Color success = AppColors.success;
  static const Color warning = Color(0xFFB45309);
  static const Color danger = Color(0xFFB42318);

  static BoxDecoration card({Color color = Colors.white}) => BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
        boxShadow: const [
          BoxShadow(color: Color(0x0D0757A6), blurRadius: 14, offset: Offset(0, 5)),
        ],
      );

  static InputDecoration input(String label, {IconData? icon}) => InputDecoration(
        labelText: label,
        prefixIcon: icon == null ? null : Icon(icon, size: 19),
        isDense: true,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: navy, width: 1.4),
        ),
      );

  static Color statusColor(String s) {
    switch (s) {
      case 'Paid':
      case 'OK':
      case 'Delivered':
      case 'Completed':
      case 'Received':
        return success;
      case 'Pending':
      case 'Partial':
      case 'In Progress':
      case 'In Transit':
      case 'Quotation':
      case 'Sales Order':
        return warning;
      case 'Low':
      case 'Cancelled':
        return danger;
      default:
        return navy;
    }
  }

  static Color categoryColor(ReportCategory c) => switch (c) {
        ReportCategory.sales => blue,
        ReportCategory.purchase => purple,
        ReportCategory.payment => green,
        ReportCategory.inventory => orange,
        ReportCategory.production => teal,
        ReportCategory.gst => red,
        ReportCategory.branch => blue,
        ReportCategory.management => purple,
        ReportCategory.additional => teal,
      };

  static IconData categoryIcon(ReportCategory c) => switch (c) {
        ReportCategory.sales => Icons.point_of_sale_outlined,
        ReportCategory.purchase => Icons.shopping_cart_outlined,
        ReportCategory.payment => Icons.account_balance_wallet_outlined,
        ReportCategory.inventory => Icons.inventory_2_outlined,
        ReportCategory.production => Icons.precision_manufacturing_outlined,
        ReportCategory.gst => Icons.receipt_long_outlined,
        ReportCategory.branch => Icons.store_mall_directory_outlined,
        ReportCategory.management => Icons.verified_user_outlined,
        ReportCategory.additional => Icons.more_horiz,
      };
}

class StatusBadge extends StatelessWidget {
  final String text;
  const StatusBadge(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = RT.statusColor(text);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text,
          style: TextStyle(color: c, fontSize: 11.5, fontWeight: FontWeight.w700)),
    );
  }
}

/// Reusable empty / error message.
class StateMessage extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? action;
  const StateMessage({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      decoration: RT.card(),
      child: Column(
        children: [
          Icon(icon, size: 42, color: RT.accent),
          const SizedBox(height: 12),
          Text(title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: RT.text)),
          const SizedBox(height: 4),
          Text(subtitle,
              textAlign: TextAlign.center, style: const TextStyle(color: RT.textSub)),
          if (action != null) ...[const SizedBox(height: 14), action!],
        ],
      ),
    );
  }
}

/// Labelled dropdown built on DropdownButton (stable API on every Flutter version).
class LabeledDropdown extends StatelessWidget {
  final String label;
  final String value;
  final List<String> items;
  final ValueChanged<String>? onChanged; // null = locked
  final double? width;

  const LabeledDropdown({
    super.key,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    this.width,
  });

  @override
  Widget build(BuildContext context) {
    final field = InputDecorator(
      decoration: RT.input(label),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: items.contains(value) ? value : null,
          isDense: true,
          isExpanded: true,
          items: items
              .map((e) => DropdownMenuItem<String>(
                  value: e, child: Text(e, overflow: TextOverflow.ellipsis)))
              .toList(),
          onChanged: onChanged == null ? null : (v) => onChanged!(v ?? value),
        ),
      ),
    );
    return width == null ? field : SizedBox(width: width, child: field);
  }
}

/// "This branch | All branches" switch. The branch itself is chosen in the app
/// header, so Reports does not need its own branch dropdown.
class ScopeToggle extends StatelessWidget {
  final String branchLabel;
  final bool allBranches;
  final ValueChanged<bool> onChanged;

  const ScopeToggle({
    super.key,
    required this.branchLabel,
    required this.allBranches,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<bool>(
      showSelectedIcon: false,
      style: SegmentedButton.styleFrom(
        visualDensity: VisualDensity.compact,
        textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
      ),
      segments: [
        ButtonSegment<bool>(value: false, label: Text(branchLabel, overflow: TextOverflow.ellipsis)),
        const ButtonSegment<bool>(value: true, label: Text('All Branches')),
      ],
      selected: {allBranches},
      onSelectionChanged: (s) => onChanged(s.first),
    );
  }
}

/// Compact KPI card: title and coloured icon on top, big value, small note.
class KpiCard extends StatelessWidget {
  final String title;
  final String value;
  final String note;
  final IconData icon;
  final Color color;
  final double? change; // percent vs previous period

  const KpiCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    this.note = '',
    this.change,
  });

  @override
  Widget build(BuildContext context) {
    final up = (change ?? 0) >= 0;
    final changeColor = up ? RT.success : RT.danger;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: RT.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(children: [
            Expanded(
              child: Text(title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 12.5, color: RT.textSub, fontWeight: FontWeight.w600)),
            ),
            Container(
              height: 30,
              width: 30,
              decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(9)),
              child: Icon(icon, size: 17, color: color),
            ),
          ]),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value,
                style: const TextStyle(
                    fontSize: 22, fontWeight: FontWeight.w800, color: RT.text)),
          ),
          const SizedBox(height: 6),
          Row(children: [
            if (change != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                    color: changeColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(up ? Icons.arrow_upward : Icons.arrow_downward,
                      size: 11, color: changeColor),
                  const SizedBox(width: 2),
                  Text('${change!.abs().toStringAsFixed(1)}%',
                      style: TextStyle(
                          fontSize: 11, color: changeColor, fontWeight: FontWeight.w700)),
                ]),
              ),
            if (change != null && note.isNotEmpty) const SizedBox(width: 6),
            if (note.isNotEmpty)
              Flexible(
                child: Text(note,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: RT.textSub)),
              ),
            if (change == null && note.isEmpty)
              const Text('No earlier data',
                  style: TextStyle(fontSize: 11.5, color: RT.textSub)),
          ]),
        ],
      ),
    );
  }
}

/// How many KPI cards per row: fills the width and avoids a lonely last row.
int kpiColumns(double width, int count, {double minWidth = 190}) {
  var max = (width / minWidth).floor();
  if (max < 1) max = 1;
  if (max > count) max = count;
  for (var c = max; c >= 2; c--) {
    if (count % c == 0) return c;
  }
  return max;
}
