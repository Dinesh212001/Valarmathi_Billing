
import '../core/network/api_client.dart';
import 'api_helpers.dart';

class AccountProfile {
  final int id;
  final String code;
  final String name;
  String legalName, gstin, pan, stateCode, addressLine, city, pincode, phone, email;

  AccountProfile({
    required this.id,
    required this.code,
    required this.name,
    this.legalName = '',
    this.gstin = '',
    this.pan = '',
    this.stateCode = '33',
    this.addressLine = '',
    this.city = '',
    this.pincode = '',
    this.phone = '',
    this.email = '',
  });

  factory AccountProfile.fromJson(Map<String, dynamic> j) => AccountProfile(
        id: apiInt(j['id']),
        code: apiStr(j['code']),
        name: apiStr(j['name']),
        legalName: apiStr(j['legalName']),
        gstin: apiStr(j['gstin']),
        pan: apiStr(j['pan']),
        stateCode: apiStr(j['stateCode']).isEmpty ? '33' : apiStr(j['stateCode']),
        addressLine: apiStr(j['addressLine']),
        city: apiStr(j['city']),
        pincode: apiStr(j['pincode']),
        phone: apiStr(j['phone']),
        email: apiStr(j['email']),
      );

  Map<String, dynamic> toBody() => {
        'legalName': legalName,
        'gstin': gstin,
        'pan': pan,
        'stateCode': stateCode,
        'addressLine': addressLine,
        'city': city,
        'pincode': pincode,
        'phone': phone,
        'email': email,
      };

  /// Text printed in the "From Address" box of a Quotation / Invoice.
  String get fromText {
    final lines = <String>[
      legalName.isNotEmpty ? legalName : name,
      if (addressLine.isNotEmpty) addressLine,
      [city, pincode].where((e) => e.isNotEmpty).join(' - '),
      if (gstin.isNotEmpty) 'GSTIN: $gstin',
      if (pan.isNotEmpty) 'PAN: $pan',
      [if (phone.isNotEmpty) 'Phone: $phone', if (email.isNotEmpty) 'Email: $email']
          .join('   '),
    ];
    return lines.where((e) => e.trim().isNotEmpty).join('\n');
  }

  /// Company block printed under the company name in the PDF header.
  /// Falls back to the given default text for what is not saved on the account.
  String headerText({
    required String defaultAddress,
    required String defaultMobile,
    required String defaultGstin,
  }) {
    final addr = addressLine.isNotEmpty
        ? [addressLine, [city, pincode].where((e) => e.isNotEmpty).join(' - ')]
            .where((e) => e.isNotEmpty)
            .join('\n')
        : defaultAddress;
    final mobile = phone.isNotEmpty ? 'Mobile: $phone' : defaultMobile;
    final gst = gstin.isNotEmpty ? gstin : defaultGstin;
    return '$addr\n$mobile\nGSTIN: $gst';
  }
}

// ==========================================
// BANK ACCOUNT MODEL
// ==========================================

class BankAccountOption {
  final String id;
  final String bankName;
  final String accountHolderName;
  final String accountNumber;
  final String ifscCode;
  final String branchName;
  final String accountType;

  const BankAccountOption({
    required this.id,
    required this.bankName,
    required this.accountHolderName,
    required this.accountNumber,
    required this.ifscCode,
    required this.branchName,
    required this.accountType,
  });

  factory BankAccountOption.fromJson(Map<String, dynamic> json) {
    String read(String camel, String snake) {
      return apiStr(json[camel] ?? json[snake]);
    }

    return BankAccountOption(
      id: read('id', 'id'),
      bankName: read('bankName', 'bank_name'),
      accountHolderName: read(
        'accountHolderName',
        'account_holder_name',
      ),
      accountNumber: read('accountNumber', 'account_number'),
      ifscCode: read('ifscCode', 'ifsc_code'),
      branchName: read('branchName', 'branch_name'),
      accountType: read('accountType', 'account_type'),
    );
  }

  String get label {
    final tail = accountNumber.length > 4
        ? accountNumber.substring(accountNumber.length - 4)
        : accountNumber;

    return '$bankName - A/c ****$tail ($accountHolderName)';
  }
}

// ==========================================
// PRODUCT MODEL
// ==========================================

class ProductPrice {
  final String code;
  final String name;
  final String category;
  final String hsnCode;
  final double quotationPrice;
  final double invoicePrice;

  const ProductPrice({
    required this.code,
    required this.name,
    required this.category,
    required this.hsnCode,
    required this.quotationPrice,
    required this.invoicePrice,
  });
}

// ==========================================
// LOOKUPS SERVICE
// ==========================================

class LookupsService {
  LookupsService._();

  static List<AccountProfile>? _profiles;

  /// GST / address of the accounts the user may use (cached).
  static Future<List<AccountProfile>> accountProfiles({bool refresh = false}) async {
    if (_profiles != null && !refresh) return _profiles!;
    final data = await ApiClient.instance.get('/lookups/business-accounts');
    _profiles = apiRows(data).map(AccountProfile.fromJson).toList();
    return _profiles!;
  }

  static Future<AccountProfile?> accountProfileByName(String name) async {
    try {
      final list = await accountProfiles(refresh: true);
      for (final a in list) {
        if (a.name == name) return a;
      }
    } catch (_) {}
    return null;
  }

  static final ApiClient _api = ApiClient.instance;

  // ========================================
  // GET BANK ACCOUNTS
  // ========================================

  static Future<List<BankAccountOption>> bankAccounts() async {
    final data = await _api.get('/lookups/bank-accounts');

    final rows = apiRows(data);

    return rows
        .map((json) => BankAccountOption.fromJson(json))
        .where(
          (bank) =>
              bank.id.isNotEmpty && bank.bankName.isNotEmpty,
        )
        .toList();
  }

  // ========================================
  // BANK ACCOUNT REQUEST BODY
  // ========================================

  static Map<String, dynamic> _bankBody(
    BankAccountOption bank,
  ) {
    return {
      'bankName': bank.bankName,
      'accountHolderName': bank.accountHolderName,
      'accountNumber': bank.accountNumber,
      'ifscCode': bank.ifscCode,
      'branchName': bank.branchName,
      'accountType': bank.accountType,
    };
  }

  // ========================================
  // CREATE BANK ACCOUNT
  // ========================================

  static Future<void> createBank(
    BankAccountOption bank,
  ) async {
    await _api.post(
      '/lookups/bank-accounts',
      _bankBody(bank),
    );
  }

  // ========================================
  // UPDATE BANK ACCOUNT
  // ========================================

  static Future<void> updateBank(
    BankAccountOption bank,
  ) async {
    await _api.put(
      '/lookups/bank-accounts/${bank.id}',
      _bankBody(bank),
    );
  }

  // ========================================
  // DELETE BANK ACCOUNT
  // ========================================

  static Future<void> deleteBank(String id) async {
    await _api.delete('/lookups/bank-accounts/$id');
  }

  // ========================================
  // GET PRODUCTS FROM BACKEND
  // ========================================

  static Future<List<ProductPrice>> catalog() async {
    // Correct backend endpoint.
    final data = await _api.get('/products');

    final rows = apiRows(data);

    final products = rows.map((json) {
      final sellingPrice = apiDouble(
        json['sellingPrice'] ??
            json['selling_price'] ??
            json['quotationPrice'] ??
            json['quotation_price'],
      );

      return ProductPrice(
        code: apiStr(json['code']),
        name: apiStr(json['name']),
        category: apiStr(
          json['category'] ?? json['categoryName'],
        ),
        hsnCode: apiStr(
          json['hsnCode'] ?? json['hsn_code'],
        ),

        // Selling price is used for sales documents.
        quotationPrice: sellingPrice,
        invoicePrice: sellingPrice,
      );
    }).where((product) {
      return product.code.isNotEmpty &&
          product.name.isNotEmpty;
    }).toList();

    return products;
  }

  // ========================================
  // FIND PRODUCT BY CODE OR NAME
  // ========================================

  static Future<ProductPrice?> productByCode(
    String codeOrName,
  ) async {
    final search = codeOrName.trim().toLowerCase();

    if (search.isEmpty) {
      return null;
    }

    final products = await catalog();

    // Search by product code.
    for (final product in products) {
      if (product.code.toLowerCase() == search) {
        return product;
      }
    }

    // Search by product name.
    for (final product in products) {
      if (product.name.toLowerCase() == search) {
        return product;
      }
    }

    return null;
  }
}
