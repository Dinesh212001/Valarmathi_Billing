import '../../../models/returns/return_enums.dart';
import '../../../models/returns/return_record_model.dart';

const List<String> _monthShortNames = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// Formats integer paise (`100 paise = ₹1`) into readable rupee currency text
/// with Indian digit grouping (for example `4500100 -> "₹45,000.00"`).
String formatPaiseAsRupees(int paise) {
  final isNegative = paise < 0;
  final absPaise = paise.abs();
  final rupees = absPaise ~/ 100;
  final remainder = (absPaise % 100).toString().padLeft(2, '0');
  final formattedWhole = _formatIndianGrouping(rupees);
  final prefix = isNegative ? '-' : '';
  return '$prefix₹$formattedWhole.$remainder';
}

String _formatIndianGrouping(int whole) {
  final digits = whole.toString();
  if (digits.length <= 3) return digits;

  final lastThree = digits.substring(digits.length - 3);
  var remaining = digits.substring(0, digits.length - 3);
  final groups = <String>[];

  while (remaining.length > 2) {
    groups.add(remaining.substring(remaining.length - 2));
    remaining = remaining.substring(0, remaining.length - 2);
  }
  if (remaining.isNotEmpty) {
    groups.add(remaining);
  }

  return '${groups.reversed.join(',')},$lastThree';
}

/// Formats a [DateTime] as `DD MMM YYYY` (for example `02 Dec 2026`).
String formatReturnDate(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = _monthShortNames[date.month - 1];
  return '$day $month ${date.year}';
}

/// Returns the display amount in integer paise for a [ReturnRecordModel].
///
/// Uses [ReturnRecordModel.totalApprovedAmountPaise] once a return has been
/// approved or completed, and falls back to
/// [ReturnRecordModel.totalRequestedAmountPaise] for pending, rejected, or
/// cancelled requests whose approved amount is zero.
int returnDisplayAmountPaise(ReturnRecordModel record) {
  if (record.status == ReturnStatus.approved ||
      record.status == ReturnStatus.completed) {
    return record.totalApprovedAmountPaise;
  }
  return record.totalRequestedAmountPaise;
}
