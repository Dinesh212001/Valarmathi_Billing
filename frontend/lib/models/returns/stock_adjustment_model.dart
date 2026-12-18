import 'return_enums.dart';
import 'return_source_document.dart';

/// Represents a single physical inventory ledger adjustment produced by a
/// return transaction.
///
/// This model records an actual stock movement after physical receipt and
/// inspection (for Sales Returns) or after physical dispatch (for Purchase
/// Returns). It is immutable and does not mutate inventory balances itself;
/// the return service prevents duplicate entries and updates stock balances.
class StockAdjustmentModel {
  /// Unique identifier for this stock ledger adjustment (for example `STK-001`).
  final String adjustmentId;

  /// Parent return record identifier (`ReturnRecordModel.returnId`).
  final String returnId;

  /// Specific return line identifier (`ReturnItemModel.returnItemId`).
  final String returnItemId;

  /// Direction of the underlying return ([ReturnType.sales] or
  /// [ReturnType.purchase]).
  final ReturnType returnType;

  /// Stable product or material identifier (`ReturnItemModel.productId`).
  final String productId;

  /// Product or material display name.
  final String productName;

  /// Stable branch identifier where inventory moved.
  final String branchId;

  /// Inventory movement direction (`stockIn` for sales returns, `stockOut` for
  /// purchase returns).
  final StockMovementDirection direction;

  /// Condition bucket affected by this movement (`resalable` or `damaged`).
  final StockCondition condition;

  /// Positive physical movement quantity in scaled integer milli-units
  /// (`1000` = `1.000`, strictly `> 0`).
  final int quantityMillis;

  /// When the physical inventory movement actually happened.
  final DateTime occurredAt;

  /// When this ledger adjustment record was created (`>= occurredAt`).
  final DateTime createdAt;

  /// Optional user or role responsible for recording the physical movement.
  final String? createdBy;

  /// Optional reference code or remarks (for example challan or bin note).
  final String? reference;

  /// Creates a validated [StockAdjustmentModel].
  StockAdjustmentModel({
    required String adjustmentId,
    required String returnId,
    required String returnItemId,
    required this.returnType,
    required String productId,
    required String productName,
    required String branchId,
    required this.direction,
    required this.condition,
    required this.quantityMillis,
    required this.occurredAt,
    required this.createdAt,
    String? createdBy,
    String? reference,
  }) : adjustmentId = _requireNonEmpty(adjustmentId, 'adjustmentId'),
       returnId = _requireNonEmpty(returnId, 'returnId'),
       returnItemId = _requireNonEmpty(returnItemId, 'returnItemId'),
       productId = _requireNonEmpty(productId, 'productId'),
       productName = _requireNonEmpty(productName, 'productName'),
       branchId = _requireNonEmpty(branchId, 'branchId'),
       createdBy = _normalizeOptional(createdBy),
       reference = _normalizeOptional(reference) {
    if (quantityMillis <= 0) {
      throw ArgumentError.value(
        quantityMillis,
        'quantityMillis',
        'Stock adjustment quantity must be greater than zero.',
      );
    }

    if (returnType == ReturnType.sales &&
        direction != StockMovementDirection.stockIn) {
      throw ArgumentError.value(
        direction,
        'direction',
        'Sales Return stock adjustments must use StockMovementDirection.stockIn.',
      );
    }

    if (returnType == ReturnType.purchase &&
        direction != StockMovementDirection.stockOut) {
      throw ArgumentError.value(
        direction,
        'direction',
        'Purchase Return stock adjustments must use StockMovementDirection.stockOut.',
      );
    }

    if (createdAt.isBefore(occurredAt)) {
      throw ArgumentError(
        'createdAt ($createdAt) cannot be earlier than occurredAt ($occurredAt).',
      );
    }
  }

  /// Convenience factory accepting a whole or fractional [quantity] via
  /// [quantityToMillis] without silent rounding.
  factory StockAdjustmentModel.fromQuantity({
    required String adjustmentId,
    required String returnId,
    required String returnItemId,
    required ReturnType returnType,
    required String productId,
    required String productName,
    required String branchId,
    required StockMovementDirection direction,
    required StockCondition condition,
    required num quantity,
    required DateTime occurredAt,
    required DateTime createdAt,
    String? createdBy,
    String? reference,
  }) {
    return StockAdjustmentModel(
      adjustmentId: adjustmentId,
      returnId: returnId,
      returnItemId: returnItemId,
      returnType: returnType,
      productId: productId,
      productName: productName,
      branchId: branchId,
      direction: direction,
      condition: condition,
      quantityMillis: quantityToMillis(quantity),
      occurredAt: occurredAt,
      createdAt: createdAt,
      createdBy: createdBy,
      reference: reference,
    );
  }

  /// Signed integer milli-units (`+quantityMillis` for stockIn,
  /// `-quantityMillis` for stockOut).
  int get signedQuantityMillis => direction == StockMovementDirection.stockIn
      ? quantityMillis
      : -quantityMillis;

  /// Display-only decimal quantity (`quantityMillis / 1000`).
  double get quantity => millisToQuantity(quantityMillis);

  /// Clean formatted quantity string for UI display.
  String get formattedQuantity => formatQuantityMillis(quantityMillis);

  /// Returns a validated copy with updated fields.
  StockAdjustmentModel copyWith({
    String? adjustmentId,
    String? returnId,
    String? returnItemId,
    ReturnType? returnType,
    String? productId,
    String? productName,
    String? branchId,
    StockMovementDirection? direction,
    StockCondition? condition,
    int? quantityMillis,
    DateTime? occurredAt,
    DateTime? createdAt,
    String? createdBy,
    bool clearCreatedBy = false,
    String? reference,
    bool clearReference = false,
  }) {
    return StockAdjustmentModel(
      adjustmentId: adjustmentId ?? this.adjustmentId,
      returnId: returnId ?? this.returnId,
      returnItemId: returnItemId ?? this.returnItemId,
      returnType: returnType ?? this.returnType,
      productId: productId ?? this.productId,
      productName: productName ?? this.productName,
      branchId: branchId ?? this.branchId,
      direction: direction ?? this.direction,
      condition: condition ?? this.condition,
      quantityMillis: quantityMillis ?? this.quantityMillis,
      occurredAt: occurredAt ?? this.occurredAt,
      createdAt: createdAt ?? this.createdAt,
      createdBy: clearCreatedBy ? null : (createdBy ?? this.createdBy),
      reference: clearReference ? null : (reference ?? this.reference),
    );
  }

  /// Serializes this stock adjustment record to a JSON-compatible map.
  Map<String, Object?> toJson() => {
    'adjustmentId': adjustmentId,
    'returnId': returnId,
    'returnItemId': returnItemId,
    'returnType': returnType.name,
    'productId': productId,
    'productName': productName,
    'branchId': branchId,
    'direction': direction.name,
    'condition': condition.name,
    'quantityMillis': quantityMillis,
    'quantityScaleFactor': quantityScaleFactor,
    'occurredAt': occurredAt.toIso8601String(),
    'createdAt': createdAt.toIso8601String(),
    'createdBy': createdBy,
    'reference': reference,
  };

  /// Reconstructs a validated [StockAdjustmentModel] from a JSON map.
  factory StockAdjustmentModel.fromJson(Map<String, Object?> json) {
    final rawScale = _readOptionalInt(json, 'quantityScaleFactor');
    if (rawScale != null && rawScale != quantityScaleFactor) {
      throw FormatException(
        'Unsupported quantityScaleFactor "$rawScale"; '
        'expected $quantityScaleFactor.',
      );
    }

    final int parsedQtyMillis;
    if (json['quantityMillis'] != null) {
      parsedQtyMillis = _readRequiredInt(json, 'quantityMillis');
    } else if (json['quantity'] != null) {
      final rawQty = json['quantity'];
      if (rawQty is! num) {
        throw const FormatException('Invalid number for "quantity".');
      }
      parsedQtyMillis = quantityToMillis(rawQty);
    } else {
      throw const FormatException('Missing "quantityMillis" or "quantity".');
    }

    return StockAdjustmentModel(
      adjustmentId: _readRequiredString(json, 'adjustmentId'),
      returnId: _readRequiredString(json, 'returnId'),
      returnItemId: _readRequiredString(json, 'returnItemId'),
      returnType: _readRequiredEnum(json, 'returnType', ReturnType.values),
      productId: _readRequiredString(json, 'productId'),
      productName: _readRequiredString(json, 'productName'),
      branchId: _readRequiredString(json, 'branchId'),
      direction: _readRequiredEnum(
        json,
        'direction',
        StockMovementDirection.values,
      ),
      condition: _readRequiredEnum(json, 'condition', StockCondition.values),
      quantityMillis: parsedQtyMillis,
      occurredAt: _readRequiredDateTime(json, 'occurredAt'),
      createdAt: _readRequiredDateTime(json, 'createdAt'),
      createdBy: _readOptionalString(json, 'createdBy'),
      reference: _readOptionalString(json, 'reference'),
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

int? _tryParseStrictInt(Object? value) {
  if (value is int) return value;
  if (value is double && value.isFinite && value == value.truncateToDouble()) {
    return value.toInt();
  }
  return null;
}

DateTime _readRequiredDateTime(Map<String, Object?> json, String key) {
  final raw = _readRequiredString(json, key);
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) {
    throw FormatException('Invalid DateTime "$raw" for "$key".');
  }
  return parsed;
}

T _readRequiredEnum<T extends Enum>(
  Map<String, Object?> json,
  String key,
  Iterable<T> values,
) {
  final raw = _readRequiredString(json, key);
  final parsed = enumFromNameOrNull(values, raw);
  if (parsed == null) {
    throw FormatException('Unsupported $key "$raw".');
  }
  return parsed;
}
