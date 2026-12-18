/// One business account (legal entity): Valarmathi Industries, Sri Valarmathi
/// Industries, Sri Valarmathi Furnitures and Appliances.
/// Comes from the backend table business_accounts. The header dropdown selects
/// one of these; every invoice / quotation / report belongs to exactly one.
class BusinessAccount {
  final int id;
  final String code; // 'VAL', 'SRI'
  final String name; // shown in the header and on documents

  const BusinessAccount({
    required this.id,
    required this.code,
    required this.name,
  });

  factory BusinessAccount.fromJson(Map<String, dynamic> json) => BusinessAccount(
        id: json['id'] is num
            ? (json['id'] as num).toInt()
            : (int.tryParse(json['id']?.toString().trim() ?? '') ?? 0),
        code: (json['code'] as String?) ?? '',
        name: (json['name'] as String?) ?? '',
      );

  /// "Overall" = all of the user's accounts together (view only, default after login).
  static const BusinessAccount overall = BusinessAccount(
    id: 0,
    code: 'ALL',
    name: 'Overall (All Accounts)',
  );

  bool get isOverall => id == 0;

  /// Compatibility alias used by existing screens.
  String get displayName => name;

  @override
  bool operator ==(Object other) => other is BusinessAccount && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// Accounts used only in offline mock mode (USE_BACKEND=false).
const List<BusinessAccount> kMockAccounts = [
  BusinessAccount(id: 1, code: 'VAL', name: 'Valarmathi Industries'),
  BusinessAccount(id: 2, code: 'SRI', name: 'Sri Valarmathi Industries'),
  BusinessAccount(
    id: 3,
    code: 'SFA',
    name: 'Sri Valarmathi Furnitures and Appliances',
  ),
];
