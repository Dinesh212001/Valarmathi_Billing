import 'return_enums.dart';

/// Fixed-point scale factor used for all ERP product quantities.
///
/// `1000` internal units represent `1.000` physical unit (precision of `0.001`),
/// allowing fractional purchase quantities (such as `2.5` meters of fabric or
/// `12.75` CFT of teak wood) alongside whole-number furniture counts without
/// binary floating-point rounding drift.
const int quantityScaleFactor = 1000;

/// Maximum decimal places supported by [quantityScaleFactor].
const int quantityDecimalPlaces = 3;

/// Converts a rupee amount (for example from legacy UI models) to integer paise.
///
/// Throws an [ArgumentError] if [rupees] is `NaN`, infinite, or negative.
int rupeesToPaise(num rupees) {
  if (rupees is double && !rupees.isFinite) {
    throw ArgumentError.value(
      rupees,
      'rupees',
      'Rupee amount must be a finite number.',
    );
  }
  if (rupees < 0) {
    throw ArgumentError.value(
      rupees,
      'rupees',
      'Rupee amount cannot be negative.',
    );
  }
  return (rupees * 100).round();
}

/// Converts a human-readable [quantity] into scaled integer milli-units
/// (`1000` = `1.000`).
///
/// Preserves whole numbers cleanly and supports up to [quantityDecimalPlaces]
/// decimal places. Throws an [ArgumentError] if [quantity] is `NaN`, infinite,
/// negative, or has finer precision than `0.001` (never silently rounds).
int quantityToMillis(num quantity) {
  if (quantity is int) {
    if (quantity < 0) {
      throw ArgumentError.value(
        quantity,
        'quantity',
        'Quantity cannot be negative.',
      );
    }
    return quantity * quantityScaleFactor;
  }

  final value = quantity.toDouble();
  if (!value.isFinite) {
    throw ArgumentError.value(
      quantity,
      'quantity',
      'Quantity must be a finite number.',
    );
  }
  if (value < 0) {
    throw ArgumentError.value(
      quantity,
      'quantity',
      'Quantity cannot be negative.',
    );
  }

  final scaled = value * quantityScaleFactor;
  final rounded = scaled.round();

  // Allow tiny IEEE-754 representation noise (e.g. 1.15 * 1000 = 1149.9999999999998)
  // while rejecting genuinely finer fractional values like 1.2345.
  if ((scaled - rounded).abs() > 1e-6) {
    throw ArgumentError.value(
      quantity,
      'quantity',
      'Quantity supports at most $quantityDecimalPlaces decimal places '
          '(minimum step 0.001).',
    );
  }

  return rounded;
}

/// Converts scaled integer milli-units (`1000` = `1.000`) to a decimal [double].
double millisToQuantity(int quantityMillis) =>
    quantityMillis / quantityScaleFactor;

/// Formats scaled integer milli-units for display (for example `10000 -> "10"`,
/// `2500 -> "2.5"`, `1250 -> "1.25"`).
String formatQuantityMillis(int quantityMillis) {
  final negative = quantityMillis < 0;
  final absMillis = quantityMillis.abs();
  final whole = absMillis ~/ quantityScaleFactor;
  final fraction = absMillis % quantityScaleFactor;

  final prefix = negative ? '-' : '';
  if (fraction == 0) {
    return '$prefix$whole';
  }

  final fracText = fraction
      .toString()
      .padLeft(quantityDecimalPlaces, '0')
      .replaceFirst(RegExp(r'0+$'), '');
  return '$prefix$whole.$fracText';
}

/// Calculates line monetary total in integer paise from scaled [quantityMillis]
/// and unit rate [unitPaise] (rounded half-up to the nearest paise).
int calculateLineAmountPaise({
  required int quantityMillis,
  required int unitPaise,
}) {
  if (quantityMillis < 0) {
    throw ArgumentError.value(
      quantityMillis,
      'quantityMillis',
      'Quantity cannot be negative.',
    );
  }
  if (unitPaise < 0) {
    throw ArgumentError.value(
      unitPaise,
      'unitPaise',
      'Unit amount in paise cannot be negative.',
    );
  }
  final scaledTotal = quantityMillis * unitPaise;
  return (scaledTotal + (quantityScaleFactor ~/ 2)) ~/ quantityScaleFactor;
}

/// Represents the external counterparty (customer or supplier) linked to a
/// [ReturnSourceDocument].
///
/// Keeping customer and supplier metadata inside a unified party model lets
/// the Returns module work without modifying `customers_screen.dart` or
/// `purchases_screen.dart`.
class ReturnSourceParty {
  /// Stable identifier (for example `CUS-1001` or `SUP-2001`).
  final String partyId;

  /// Display name of the customer or supplier.
  final String name;

  /// Contact phone number when available.
  final String? phone;

  /// Contact email address when available.
  final String? email;

  /// Billing or dispatch address when available.
  final String? address;

  /// GST registration number when available.
  final String? gstNumber;

  /// Creates a validated [ReturnSourceParty].
  ReturnSourceParty({
    required String partyId,
    required String name,
    String? phone,
    String? email,
    String? address,
    String? gstNumber,
  }) : partyId = _requireNonEmpty(partyId, 'partyId'),
       name = _requireNonEmpty(name, 'name'),
       phone = _normalizeOptional(phone),
       email = _normalizeOptional(email),
       address = _normalizeOptional(address),
       gstNumber = _normalizeOptional(gstNumber);

  /// Serializes this party to a JSON-compatible map.
  Map<String, Object?> toJson() => {
    'partyId': partyId,
    'name': name,
    'phone': phone,
    'email': email,
    'address': address,
    'gstNumber': gstNumber,
  };

  /// Reconstructs a [ReturnSourceParty] from a JSON map.
  factory ReturnSourceParty.fromJson(Map<String, Object?> json) {
    return ReturnSourceParty(
      partyId: _readRequiredString(json, 'partyId'),
      name: _readRequiredString(json, 'name'),
      phone: _readOptionalString(json, 'phone'),
      email: _readOptionalString(json, 'email'),
      address: _readOptionalString(json, 'address'),
      gstNumber: _readOptionalString(json, 'gstNumber'),
    );
  }
}

/// Represents a single billable or purchased line item on an original invoice.
///
/// Each line carries a stable [lineId], [productId], and scaled integer
/// [originalQuantityMillis] (`1000` = `1.000` unit) so partial returns and
/// stock adjustments remain exact for both whole and fractional quantities.
class ReturnSourceLineItem {
  /// Stable line identifier within the invoice (for example `INV-2026-001-L1`).
  final String lineId;

  /// Stable product or raw-material identifier (for example `FG-SOF-001`).
  final String productId;

  /// Product or material display name.
  final String productName;

  /// Optional unit of measure (for example `Pieces`, `Rolls`, `CFT`, `Meters`).
  final String? unit;

  /// Total quantity originally sold or purchased, scaled by
  /// [quantityScaleFactor] (`1000` = `1.000`, strictly `> 0`).
  final int originalQuantityMillis;

  /// Unit price in integer paise (`100 paise = ₹1`, `>= 0`).
  final int unitPricePaise;

  /// Unit purchase/cost value in integer paise where applicable (`>= 0`).
  final int? unitCostPaise;

  /// Creates a validated [ReturnSourceLineItem] using scaled integer
  /// [originalQuantityMillis] (`1000` = `1.000`).
  ReturnSourceLineItem({
    required String lineId,
    required String productId,
    required String productName,
    String? unit,
    required this.originalQuantityMillis,
    required this.unitPricePaise,
    this.unitCostPaise,
  }) : lineId = _requireNonEmpty(lineId, 'lineId'),
       productId = _requireNonEmpty(productId, 'productId'),
       productName = _requireNonEmpty(productName, 'productName'),
       unit = _normalizeOptional(unit) {
    if (originalQuantityMillis <= 0) {
      throw ArgumentError.value(
        originalQuantityMillis,
        'originalQuantityMillis',
        'Original quantity must be greater than zero.',
      );
    }
    if (unitPricePaise < 0) {
      throw ArgumentError.value(
        unitPricePaise,
        'unitPricePaise',
        'Unit price in paise cannot be negative.',
      );
    }
    if (unitCostPaise != null && unitCostPaise! < 0) {
      throw ArgumentError.value(
        unitCostPaise,
        'unitCostPaise',
        'Unit cost in paise cannot be negative.',
      );
    }
  }

  /// Convenience factory accepting a whole or fractional [originalQuantity]
  /// (converted via [quantityToMillis] without silent rounding).
  factory ReturnSourceLineItem.fromQuantity({
    required String lineId,
    required String productId,
    required String productName,
    String? unit,
    required num originalQuantity,
    required int unitPricePaise,
    int? unitCostPaise,
  }) {
    return ReturnSourceLineItem(
      lineId: lineId,
      productId: productId,
      productName: productName,
      unit: unit,
      originalQuantityMillis: quantityToMillis(originalQuantity),
      unitPricePaise: unitPricePaise,
      unitCostPaise: unitCostPaise,
    );
  }

  /// Original quantity as a decimal value (`originalQuantityMillis / 1000`).
  double get originalQuantity => millisToQuantity(originalQuantityMillis);

  /// Clean formatted original quantity for UI labels.
  String get formattedOriginalQuantity =>
      formatQuantityMillis(originalQuantityMillis);

  /// Returns the effective unit amount in paise for the given [returnType].
  ///
  /// Uses [unitCostPaise] when available for purchase returns, otherwise falls
  /// back to [unitPricePaise].
  int effectiveUnitPaiseFor(ReturnType returnType) {
    if (returnType == ReturnType.purchase && unitCostPaise != null) {
      return unitCostPaise!;
    }
    return unitPricePaise;
  }

  /// Total value of the original line quantity in integer paise.
  int originalTotalPaiseFor(ReturnType returnType) => calculateLineAmountPaise(
    quantityMillis: originalQuantityMillis,
    unitPaise: effectiveUnitPaiseFor(returnType),
  );

  /// Serializes this line item to a JSON-compatible map, preserving exact
  /// scaled integer precision.
  Map<String, Object?> toJson() => {
    'lineId': lineId,
    'productId': productId,
    'productName': productName,
    'unit': unit,
    'originalQuantityMillis': originalQuantityMillis,
    'quantityScaleFactor': quantityScaleFactor,
    'unitPricePaise': unitPricePaise,
    'unitCostPaise': unitCostPaise,
  };

  /// Reconstructs a [ReturnSourceLineItem] from a JSON map.
  ///
  /// Reads exact `originalQuantityMillis` when present (verifying any supplied
  /// `quantityScaleFactor`), or parses `originalQuantity` safely without silent
  /// rounding.
  factory ReturnSourceLineItem.fromJson(Map<String, Object?> json) {
    final rawScale = _readOptionalInt(json, 'quantityScaleFactor');
    if (rawScale != null && rawScale != quantityScaleFactor) {
      throw FormatException(
        'Unsupported quantityScaleFactor "$rawScale"; '
        'expected $quantityScaleFactor.',
      );
    }

    final int parsedQtyMillis;
    if (json['originalQuantityMillis'] != null) {
      parsedQtyMillis = _readRequiredInt(json, 'originalQuantityMillis');
    } else if (json['originalQuantity'] != null) {
      parsedQtyMillis = quantityToMillis(
        _readRequiredNum(json, 'originalQuantity'),
      );
    } else {
      throw const FormatException(
        'Missing "originalQuantityMillis" or "originalQuantity".',
      );
    }

    return ReturnSourceLineItem(
      lineId: _readRequiredString(json, 'lineId'),
      productId: _readRequiredString(json, 'productId'),
      productName: _readRequiredString(json, 'productName'),
      unit: _readOptionalString(json, 'unit'),
      originalQuantityMillis: parsedQtyMillis,
      unitPricePaise: _readRequiredInt(json, 'unitPricePaise'),
      unitCostPaise: _readOptionalInt(json, 'unitCostPaise'),
    );
  }
}

/// Represents the original sales invoice or purchase bill from which a return
/// request is initiated.
class ReturnSourceDocument {
  /// Stable internal identifier (for example `DOC-INV-2026-001`).
  final String documentId;

  /// Human-readable invoice/purchase number (for example `INV-2026-001`).
  final String documentNumber;

  /// Distinguishes sales invoices ([ReturnType.sales]) from purchase bills
  /// ([ReturnType.purchase]).
  final ReturnType returnType;

  /// Stable branch identifier (for example `BR-SALEM`).
  final String branchId;

  /// Branch display name for UI presentation (for example `Salem Branch`).
  final String branchName;

  /// Timestamp of the original invoice or purchase bill.
  final DateTime documentDate;

  /// Customer (sales) or supplier (purchase) details.
  final ReturnSourceParty party;

  /// Original invoice/purchase lifecycle status (for example `Paid`, `Issued`).
  final String? documentStatus;

  /// Grand total of the original invoice/purchase in integer paise.
  final int? _grandTotalPaise;

  /// Paid amount of the original invoice/purchase in integer paise.
  final int paidAmountPaise;

  /// Outstanding amount of the original invoice/purchase in integer paise.
  final int? _outstandingAmountPaise;

  /// Unmodifiable list of original invoice line items.
  final List<ReturnSourceLineItem> items;

  /// Creates a validated [ReturnSourceDocument].
  ReturnSourceDocument({
    required String documentId,
    required String documentNumber,
    required this.returnType,
    required String branchId,
    String? branchName,
    required this.documentDate,
    required this.party,
    String? documentStatus,
    int? grandTotalPaise,
    this.paidAmountPaise = 0,
    int? outstandingAmountPaise,
    required List<ReturnSourceLineItem> items,
  }) : documentId = _requireNonEmpty(documentId, 'documentId'),
       documentNumber = _requireNonEmpty(documentNumber, 'documentNumber'),
       branchId = _requireNonEmpty(branchId, 'branchId'),
       branchName = _normalizeOptional(branchName) ?? branchId.trim(),
       documentStatus = _normalizeOptional(documentStatus),
       _grandTotalPaise = grandTotalPaise,
       _outstandingAmountPaise = outstandingAmountPaise,
       items = List<ReturnSourceLineItem>.unmodifiable(items) {
    if (this.items.isEmpty) {
      throw ArgumentError.value(
        items,
        'items',
        'Source document must contain at least one line item.',
      );
    }

    final seenLineIds = <String>{};
    for (final item in this.items) {
      if (!seenLineIds.add(item.lineId)) {
        throw ArgumentError.value(
          item.lineId,
          'items',
          'Duplicate lineId "${item.lineId}" found in source document.',
        );
      }
    }
  }

  /// Stable customer or supplier identifier.
  String get partyId => party.partyId;

  /// Customer or supplier display name.
  String get partyName => party.name;

  /// Customer or supplier phone number when available.
  String? get partyPhone => party.phone;

  /// Customer or supplier email address when available.
  String? get partyEmail => party.email;

  /// Total quantity across all lines in scaled integer milli-units.
  int get totalOriginalQuantityMillis =>
      items.fold<int>(0, (sum, item) => sum + item.originalQuantityMillis);

  /// Total quantity across all lines as a decimal value.
  double get totalOriginalQuantity =>
      millisToQuantity(totalOriginalQuantityMillis);

  /// Total original document value in integer paise.
  int get totalAmountPaise => _grandTotalPaise ?? items.fold<int>(
    0,
    (sum, item) => sum + item.originalTotalPaiseFor(returnType),
  );

  /// Outstanding unpaid amount in integer paise.
  int get outstandingAmountPaise =>
      _outstandingAmountPaise ??
      (totalAmountPaise - paidAmountPaise).clamp(0, totalAmountPaise);

  /// Finds an original line item by its stable [lineId], or returns `null`.
  ReturnSourceLineItem? findLineById(String lineId) {
    for (final item in items) {
      if (item.lineId == lineId) return item;
    }
    return null;
  }

  /// Serializes this source document to a JSON-compatible map.
  Map<String, Object?> toJson() => {
    'documentId': documentId,
    'documentNumber': documentNumber,
    'returnType': returnType.name,
    'branchId': branchId,
    'branchName': branchName,
    'documentDate': documentDate.toIso8601String(),
    'party': party.toJson(),
    'documentStatus': documentStatus,
    'items': items.map((item) => item.toJson()).toList(growable: false),
  };

  /// Reconstructs a [ReturnSourceDocument] from a JSON map.
  factory ReturnSourceDocument.fromJson(Map<String, Object?> json) {
    final rawReturnType = _readRequiredString(json, 'returnType');
    final parsedReturnType = enumFromNameOrNull(
      ReturnType.values,
      rawReturnType,
    );
    if (parsedReturnType == null) {
      throw FormatException('Unsupported returnType "$rawReturnType".');
    }

    final rawDate = _readRequiredString(json, 'documentDate');
    final parsedDate = DateTime.tryParse(rawDate);
    if (parsedDate == null) {
      throw FormatException('Invalid documentDate "$rawDate".');
    }

    final partyMap = _readRequiredMap(json, 'party');
    final rawItems = _readRequiredList(json, 'items');
    final parsedItems = <ReturnSourceLineItem>[];
    for (final entry in rawItems) {
      if (entry is! Map<Object?, Object?>) {
        throw const FormatException('Each item entry must be a JSON object.');
      }
      parsedItems.add(ReturnSourceLineItem.fromJson(_castStringMap(entry)));
    }

    final rawGrandTotal = json['grandTotal'];
    final rawPaidAmount = json['paidAmount'];
    final rawOutstanding = json['outstandingAmount'];

    return ReturnSourceDocument(
      documentId: _readRequiredString(json, 'documentId'),
      documentNumber: _readRequiredString(json, 'documentNumber'),
      returnType: parsedReturnType,
      branchId: _readRequiredString(json, 'branchId'),
      branchName: _readOptionalString(json, 'branchName'),
      documentDate: parsedDate,
      party: ReturnSourceParty.fromJson(partyMap),
      documentStatus: _readOptionalString(json, 'documentStatus'),
      grandTotalPaise: rawGrandTotal is num && rawGrandTotal >= 0
          ? rupeesToPaise(rawGrandTotal)
          : null,
      paidAmountPaise: rawPaidAmount is num && rawPaidAmount >= 0
          ? rupeesToPaise(rawPaidAmount)
          : 0,
      outstandingAmountPaise: rawOutstanding is num && rawOutstanding >= 0
          ? rupeesToPaise(rawOutstanding)
          : null,
      items: parsedItems,
    );
  }
}

String _requireNonEmpty(String value, String fieldName) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) {
    throw ArgumentError.value(value, fieldName, '$fieldName cannot be empty.');
  }
  return trimmed;
}

String? _normalizeOptional(String? value) {
  if (value == null) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

String _readRequiredString(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('Missing or invalid string for "$key".');
  }
  return value;
}

String? _readOptionalString(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null) return null;
  if (value is! String) {
    throw FormatException('Invalid string for "$key".');
  }
  return _normalizeOptional(value);
}

int _readRequiredInt(Map<String, Object?> json, String key) {
  final parsed = _tryParseStrictInt(json[key]);
  if (parsed == null) {
    throw FormatException('Missing or invalid integer for "$key".');
  }
  return parsed;
}

int? _readOptionalInt(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null) return null;
  final parsed = _tryParseStrictInt(value);
  if (parsed == null) {
    throw FormatException('Invalid integer for "$key".');
  }
  return parsed;
}

num _readRequiredNum(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is num) return value;
  throw FormatException('Missing or invalid number for "$key".');
}

int? _tryParseStrictInt(Object? value) {
  if (value is int) return value;
  if (value is double && value.isFinite && value == value.truncateToDouble()) {
    return value.toInt();
  }
  return null;
}

Map<String, Object?> _readRequiredMap(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! Map<Object?, Object?>) {
    throw FormatException('Missing or invalid object for "$key".');
  }
  return _castStringMap(value);
}

List<Object?> _readRequiredList(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! List<Object?>) {
    throw FormatException('Missing or invalid list for "$key".');
  }
  return value;
}

Map<String, Object?> _castStringMap(Map<Object?, Object?> raw) {
  final result = <String, Object?>{};
  for (final entry in raw.entries) {
    final key = entry.key;
    if (key is! String) {
      throw const FormatException('JSON object keys must be strings.');
    }
    result[key] = entry.value;
  }
  return result;
}
