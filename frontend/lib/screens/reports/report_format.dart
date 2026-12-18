// Formatting helpers shared by the Reports module (pure Dart).

const List<String> kMonths = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

const String kAllBranches = 'All Branches';

/// Branch names shown in the filters. Replace with the real branch list.
const List<String> kBranchNames = ['Salem Branch', 'Chennai Branch', 'Coimbatore Branch'];
const String kCompany = 'Valarmathi Industries';

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

String _two(int n) => n.toString().padLeft(2, '0');

String fmtDate(DateTime d) => '${_two(d.day)}-${_two(d.month)}-${d.year}';

String fmtDateTime(DateTime d) => '${fmtDate(d)} ${_two(d.hour)}:${_two(d.minute)}';

String monthLabel(DateTime d) => '${kMonths[d.month - 1]} ${d.year}';

/// Indian digit grouping, e.g. 4,85,000.00. Use pdf: true for PDF output
/// (the default PDF fonts have no rupee glyph).
String fmtMoney(num v, {int decimals = 0, bool pdf = false}) {
  final neg = v < 0;
  final fixed = v.abs().toStringAsFixed(decimals);
  final parts = fixed.split('.');
  var digits = parts[0];
  if (digits.length > 3) {
    final last3 = digits.substring(digits.length - 3);
    var rest = digits.substring(0, digits.length - 3);
    final groups = <String>[];
    while (rest.length > 2) {
      groups.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) groups.insert(0, rest);
    digits = '${groups.join(',')},$last3';
  }
  final dec = decimals > 0 ? '.${parts[1]}' : '';
  return '${neg ? '-' : ''}${pdf ? 'Rs. ' : '\u20B9'}$digits$dec';
}

/// Short form for chart axes: 1.2L, 45K.
String fmtCompact(double v) {
  final a = v.abs();
  if (a >= 10000000) return '${(v / 10000000).toStringAsFixed(1)}Cr';
  if (a >= 100000) return '${(v / 100000).toStringAsFixed(1)}L';
  if (a >= 1000) return '${(v / 1000).toStringAsFixed(0)}K';
  return v.toStringAsFixed(0);
}

/// Text shown for one table cell.
String fmtCell(Object v, {bool money = false, bool pdf = false}) {
  if (v is DateTime) {
    final hasTime = v.hour != 0 || v.minute != 0;
    return hasTime ? fmtDateTime(v) : fmtDate(v);
  }
  if (money && v is num) return fmtMoney(v, decimals: 2, pdf: pdf);
  if (v is double) return v.toStringAsFixed(v == v.roundToDouble() ? 0 : 2);
  return v.toString();
}
