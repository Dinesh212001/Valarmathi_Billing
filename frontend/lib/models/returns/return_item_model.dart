import 'return_source_document.dart';

/// Represents a single returned product or material line inside a return
/// request, linked back to a [ReturnSourceLineItem] by [sourceLineId].
///
/// All quantities are stored as scaled integer milli-units
/// (`1000` = `1.000`, using [quantityScaleFactor] from
/// `return_source_document.dart`) and all monetary values are stored in integer
/// paise (`100 paise = ₹1`).
class ReturnItemModel {
  /// Stable identifier for this return line item (for example `RET-001-L1`).
  final String returnItemId;

  /// Stable identifier of the original invoice/purchase line
  /// ([ReturnSourceLineItem.lineId]).
  final String sourceLineId;

  /// Stable product or material identifier ([ReturnSourceLineItem.productId]).
  final String productId;

  /// Display name of the product or material at the time of return.
  final String productName;

  /// Optional unit of measure (for example `Pieces`, `Meters`, `CFT`).
  final String? unit;

  /// Historical unit rate snapshot in integer paise (`>= 0`).
  ///
  /// The service creating this model must populate this value from
  /// `ReturnSourceLineItem.effectiveUnitPaiseFor(returnType)` at creation time
  /// so later catalog or invoice edits do not alter historical return values.
  final int unitPricePaise;

  /// Quantity requested for return in scaled integer milli-units (`>= 0`).
  final int requestedQuantityMillis;

  /// Quantity approved for return in scaled integer milli-units
  /// (`0 <= approvedQuantityMillis <= requestedQuantityMillis`).
  ///
  /// Zero is valid while a line is pending, rejected, or excluded during
  /// partial approval. The parent return record and service layer own all
  /// approval and rejection decisions.
  final int approvedQuantityMillis;

  /// Portion of returned quantity inspected as resalable, in milli-units (`>= 0`).
  ///
  /// Must be `0` when [isConditionInspected] is `false`.
  final int resalableQuantityMillis;

  /// Portion of returned quantity inspected as damaged, in milli-units (`>= 0`).
  ///
  /// Must be `0` when [isConditionInspected] is `false`.
  final int damagedQuantityMillis;

  /// Whether condition inspection has been completed for this line.
  ///
  /// - When `false`, both [resalableQuantityMillis] and
  ///   [damagedQuantityMillis] must be `0`.
  /// - When `true`, [resalableQuantityMillis] + [damagedQuantityMillis] must
  ///   equal [approvedQuantityMillis].
  final bool isConditionInspected;

  /// Optional line-level inspection notes explaining defects or condition.
  final String? inspectionNotes;

  /// Creates a validated [ReturnItemModel].
  ReturnItemModel({
    required String returnItemId,
    required String sourceLineId,
    required String productId,
    required String productName,
    String? unit,
    required this.unitPricePaise,
    required this.requestedQuantityMillis,
    this.approvedQuantityMillis = 0,
    this.resalableQuantityMillis = 0,
    this.damagedQuantityMillis = 0,
    this.isConditionInspected = false,
    String? inspectionNotes,
  }) : returnItemId = _requireNonEmpty(returnItemId, 'returnItemId'),
       sourceLineId = _requireNonEmpty(sourceLineId, 'sourceLineId'),
       productId = _requireNonEmpty(productId, 'productId'),
       productName = _requireNonEmpty(productName, 'productName'),
       unit = _normalizeOptional(unit),
       inspectionNotes = _normalizeOptional(inspectionNotes) {
    _validateNonNegative(unitPricePaise, 'unitPricePaise');
    _validateNonNegative(requestedQuantityMillis, 'requestedQuantityMillis');
    _validateNonNegative(approvedQuantityMillis, 'approvedQuantityMillis');
    _validateNonNegative(resalableQuantityMillis, 'resalableQuantityMillis');
    _validateNonNegative(damagedQuantityMillis, 'damagedQuantityMillis');

    if (approvedQuantityMillis > requestedQuantityMillis) {
      throw ArgumentError.value(
        approvedQuantityMillis,
        'approvedQuantityMillis',
        'Approved quantity ($approvedQuantityMillis) cannot exceed '
            'requested quantity ($requestedQuantityMillis).',
      );
    }

    if (isConditionInspected) {
      final conditionSumMillis =
          resalableQuantityMillis + damagedQuantityMillis;
      if (conditionSumMillis != approvedQuantityMillis) {
        throw ArgumentError(
          'Resalable ($resalableQuantityMillis) + damaged '
          '($damagedQuantityMillis) quantity must equal approved quantity '
          '($approvedQuantityMillis) when condition inspection is completed.',
        );
      }
    } else if (resalableQuantityMillis != 0 || damagedQuantityMillis != 0) {
      throw ArgumentError(
        'Resalable ($resalableQuantityMillis) and damaged '
        '($damagedQuantityMillis) quantities must both be zero when '
        'isConditionInspected is false.',
      );
    }
  }

  /// Convenience factory accepting whole or fractional quantities via
  /// [quantityToMillis] without silent rounding.
  factory ReturnItemModel.fromQuantities({
    required String returnItemId,
    required String sourceLineId,
    required String productId,
    required String productName,
    String? unit,
    required int unitPricePaise,
    required num requestedQuantity,
    num approvedQuantity = 0,
    num resalableQuantity = 0,
    num damagedQuantity = 0,
    bool isConditionInspected = false,
    String? inspectionNotes,
  }) {
    return ReturnItemModel(
      returnItemId: returnItemId,
      sourceLineId: sourceLineId,
      productId: productId,
      productName: productName,
      unit: unit,
      unitPricePaise: unitPricePaise,
      requestedQuantityMillis: quantityToMillis(requestedQuantity),
      approvedQuantityMillis: quantityToMillis(approvedQuantity),
      resalableQuantityMillis: quantityToMillis(resalableQuantity),
      damagedQuantityMillis: quantityToMillis(damagedQuantity),
      isConditionInspected: isConditionInspected,
      inspectionNotes: inspectionNotes,
    );
  }

  /// Requested quantity as a decimal value (`requestedQuantityMillis / 1000`).
  double get requestedQuantity => millisToQuantity(requestedQuantityMillis);

  /// Approved quantity as a decimal value (`approvedQuantityMillis / 1000`).
  double get approvedQuantity => millisToQuantity(approvedQuantityMillis);

  /// Resalable quantity as a decimal value (`resalableQuantityMillis / 1000`).
  double get resalableQuantity => millisToQuantity(resalableQuantityMillis);

  /// Damaged quantity as a decimal value (`damagedQuantityMillis / 1000`).
  double get damagedQuantity => millisToQuantity(damagedQuantityMillis);

  /// Formatted requested quantity for UI display.
  String get formattedRequestedQuantity =>
      formatQuantityMillis(requestedQuantityMillis);

  /// Formatted approved quantity for UI display.
  String get formattedApprovedQuantity =>
      formatQuantityMillis(approvedQuantityMillis);

  /// Formatted resalable quantity for UI display.
  String get formattedResalableQuantity =>
      formatQuantityMillis(resalableQuantityMillis);

  /// Formatted damaged quantity for UI display.
  String get formattedDamagedQuantity =>
      formatQuantityMillis(damagedQuantityMillis);

  /// Monetary total of [requestedQuantityMillis] in integer paise.
  int get requestedAmountPaise => calculateLineAmountPaise(
    quantityMillis: requestedQuantityMillis,
    unitPaise: unitPricePaise,
  );

  /// Monetary total of [approvedQuantityMillis] in integer paise.
  int get approvedAmountPaise => calculateLineAmountPaise(
    quantityMillis: approvedQuantityMillis,
    unitPaise: unitPricePaise,
  );

  /// Monetary value of [resalableQuantityMillis] in integer paise.
  int get resalableAmountPaise => calculateLineAmountPaise(
    quantityMillis: resalableQuantityMillis,
    unitPaise: unitPricePaise,
  );

  /// Monetary value of [damagedQuantityMillis] in integer paise.
  int get damagedAmountPaise => calculateLineAmountPaise(
    quantityMillis: damagedQuantityMillis,
    unitPaise: unitPricePaise,
  );

  /// Returns a validated copy with updated fields.
  ReturnItemModel copyWith({
    String? returnItemId,
    String? sourceLineId,
    String? productId,
    String? productName,
    String? unit,
    bool clearUnit = false,
    int? unitPricePaise,
    int? requestedQuantityMillis,
    int? approvedQuantityMillis,
    int? resalableQuantityMillis,
    int? damagedQuantityMillis,
    bool? isConditionInspected,
    String? inspectionNotes,
    bool clearInspectionNotes = false,
  }) {
    return ReturnItemModel(
      returnItemId: returnItemId ?? this.returnItemId,
      sourceLineId: sourceLineId ?? this.sourceLineId,
      productId: productId ?? this.productId,
      productName: productName ?? this.productName,
      unit: clearUnit ? null : (unit ?? this.unit),
      unitPricePaise: unitPricePaise ?? this.unitPricePaise,
      requestedQuantityMillis:
          requestedQuantityMillis ?? this.requestedQuantityMillis,
      approvedQuantityMillis:
          approvedQuantityMillis ?? this.approvedQuantityMillis,
      resalableQuantityMillis:
          resalableQuantityMillis ?? this.resalableQuantityMillis,
      damagedQuantityMillis:
          damagedQuantityMillis ?? this.damagedQuantityMillis,
      isConditionInspected: isConditionInspected ?? this.isConditionInspected,
      inspectionNotes: clearInspectionNotes
          ? null
          : (inspectionNotes ?? this.inspectionNotes),
    );
  }

  /// Serializes this return line item to a JSON-compatible map.
  Map<String, Object?> toJson() => {
    'returnItemId': returnItemId,
    'sourceLineId': sourceLineId,
    'productId': productId,
    'productName': productName,
    'unit': unit,
    'unitPricePaise': unitPricePaise,
    'requestedQuantityMillis': requestedQuantityMillis,
    'approvedQuantityMillis': approvedQuantityMillis,
    'resalableQuantityMillis': resalableQuantityMillis,
    'damagedQuantityMillis': damagedQuantityMillis,
    'quantityScaleFactor': quantityScaleFactor,
    'isConditionInspected': isConditionInspected,
    'inspectionNotes': inspectionNotes,
  };

  /// Reconstructs a validated [ReturnItemModel] from a JSON map.
  factory ReturnItemModel.fromJson(Map<String, Object?> json) {
    final rawScale = _readOptionalInt(json, 'quantityScaleFactor');
    if (rawScale != null && rawScale != quantityScaleFactor) {
      throw FormatException(
        'Unsupported quantityScaleFactor "$rawScale"; '
        'expected $quantityScaleFactor.',
      );
    }

    return ReturnItemModel(
      returnItemId: _readRequiredString(json, 'returnItemId'),
      sourceLineId: _readRequiredString(json, 'sourceLineId'),
      productId: _readRequiredString(json, 'productId'),
      productName: _readRequiredString(json, 'productName'),
      unit: _readOptionalString(json, 'unit'),
      unitPricePaise: _readRequiredInt(json, 'unitPricePaise'),
      requestedQuantityMillis: _readQuantityMillis(
        json,
        millisKey: 'requestedQuantityMillis',
        decimalKey: 'requestedQuantity',
        required: true,
      ),
      approvedQuantityMillis: _readQuantityMillis(
        json,
        millisKey: 'approvedQuantityMillis',
        decimalKey: 'approvedQuantity',
        required: false,
      ),
      resalableQuantityMillis: _readQuantityMillis(
        json,
        millisKey: 'resalableQuantityMillis',
        decimalKey: 'resalableQuantity',
        required: false,
      ),
      damagedQuantityMillis: _readQuantityMillis(
        json,
        millisKey: 'damagedQuantityMillis',
        decimalKey: 'damagedQuantity',
        required: false,
      ),
      isConditionInspected: _readOptionalBool(json, 'isConditionInspected'),
      inspectionNotes: _readOptionalString(json, 'inspectionNotes'),
    );
  }
}

void _validateNonNegative(int value, String fieldName) {
  if (value < 0) {
    throw ArgumentError.value(
      value,
      fieldName,
      '$fieldName cannot be negative.',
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

int _readQuantityMillis(
  Map<String, Object?> json, {
  required String millisKey,
  required String decimalKey,
  required bool required,
}) {
  if (json[millisKey] != null) {
    return _readRequiredInt(json, millisKey);
  }
  if (json[decimalKey] != null) {
    final value = json[decimalKey];
    if (value is! num) {
      throw FormatException('Invalid number for "$decimalKey".');
    }
    return quantityToMillis(value);
  }
  if (required) {
    throw FormatException('Missing "$millisKey" or "$decimalKey".');
  }
  return 0;
}

bool _readOptionalBool(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null) return false;
  if (value is bool) return value;
  throw FormatException('Invalid boolean for "$key".');
}

int? _tryParseStrictInt(Object? value) {
  if (value is int) return value;
  if (value is double && value.isFinite && value == value.truncateToDouble()) {
    return value.toInt();
  }
  return null;
}
