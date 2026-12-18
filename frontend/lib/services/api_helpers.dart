import '../core/network/api_client.dart';

/// Date helpers.
/// The backend always uses YYYY-MM-DD. The screens show:
///   Sales Order dates : DD-MM-YYYY
///   Quotation date    : YYYY-MM-DD, "valid until": 14 Dec 2026
///   Invoice dates     : YYYY-MM-DD
class ApiDates {
  ApiDates._();

  static const List<String> _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  static String _two(int v) => v.toString().padLeft(2, '0');

  static DateTime? _valid(int y, int m, int d) {
    if (m < 1 || m > 12 || d < 1 || d > 31) return null;
    final date = DateTime(y, m, d);
    return date.year == y && date.month == m && date.day == d ? date : null;
  }

  /// Any of: 2026-12-14, 14-12-2026, 14/12/2026, 14 Dec 2026 -> '2026-12-14'.
  /// Returns null when empty or not a date (e.g. 'Not specified').
  static String? toIso(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return null;

    DateTime? date;

    final iso = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})').firstMatch(text);
    if (iso != null) {
      date = _valid(
        int.parse(iso.group(1)!),
        int.parse(iso.group(2)!),
        int.parse(iso.group(3)!),
      );
    }

    final dmy = RegExp(r'^(\d{1,2})[-/](\d{1,2})[-/](\d{4})$').firstMatch(text);
    if (date == null && dmy != null) {
      date = _valid(
        int.parse(dmy.group(3)!),
        int.parse(dmy.group(2)!),
        int.parse(dmy.group(1)!),
      );
    }

    final named = RegExp(r'^(\d{1,2})\s+([A-Za-z]{3})\s+(\d{4})$').firstMatch(text);
    if (date == null && named != null) {
      final month = _months.indexWhere(
        (m) => m.toLowerCase() == named.group(2)!.toLowerCase(),
      );
      if (month >= 0) {
        date = _valid(
          int.parse(named.group(3)!),
          month + 1,
          int.parse(named.group(1)!),
        );
      }
    }

    if (date == null) return null;
    return '${date.year}-${_two(date.month)}-${_two(date.day)}';
  }

  static DateTime? _parse(String? iso) {
    final text = toIso(iso);
    return text == null ? null : DateTime.parse(text);
  }

  /// '2026-12-14' -> '14-12-2026'
  static String toDmy(String? iso) {
    final d = _parse(iso);
    return d == null ? '' : '${_two(d.day)}-${_two(d.month)}-${d.year}';
  }

  /// '2026-12-14' -> '14 Dec 2026'
  static String toDayMonthYear(String? iso) {
    final d = _parse(iso);
    return d == null ? '' : '${_two(d.day)} ${_months[d.month - 1]} ${d.year}';
  }
}

/// Small helpers shared by the Sales Order, Quotation and Invoice services.
String apiStr(dynamic v) => v?.toString() ?? '';

double apiDouble(dynamic v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString().trim() ?? '') ?? fallback;
}

int apiInt(dynamic v, [int fallback = 0]) =>
    apiDouble(v, fallback.toDouble()).round();

int? apiNullableInt(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toInt();
  return num.tryParse(v.toString().trim())?.toInt();
}

double? apiNullableDouble(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString().trim());
}

/// Normalizes dynamic JSON arrays of IDs (e.g. `["1"]`, `[2]`, `[1, "2"]`).
List<int> apiIntList(dynamic v) {
  if (v is! Iterable) return const [];
  return v.map(apiNullableInt).whereType<int>().toList();
}

Map<String, dynamic> apiMap(dynamic v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

List<Map<String, dynamic>> apiRows(dynamic v) => v is List
    ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
    : <Map<String, dynamic>>[];

double apiMoney(double v) => (v * 100).roundToDouble() / 100;

/// Loads the list at [path], then the full record (with items) of every row.
Future<List<Map<String, dynamic>>> apiLoadAll(String path) async {
  final api = ApiClient.instance;
  final list = apiRows(await api.get(path));
  final details = await Future.wait(
    list.map((row) => api.get('$path/${row['id']}')),
  );
  return [
    for (var i = 0; i < list.length; i++) {...list[i], ...apiMap(details[i])},
  ];
}
