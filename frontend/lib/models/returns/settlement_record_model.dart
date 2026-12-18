import 'return_enums.dart';

/// Represents a single financial settlement transaction (refund, credit note,
/// debit adjustment, or replacement value record) linked to a parent
/// `ReturnRecordModel` via [returnId].
///
/// One return may have multiple [SettlementRecordModel] entries to support
/// partial refunds or staggered supplier credits. Aggregate settlement status,
/// over-settlement protection, and outstanding balance calculation belong in the
/// service layer rather than inside an individual transaction record.
///
/// Note: If [method] is [SettlementMethod.productReplacement], physical
/// replacement fulfillment may require separate handling and must not be assumed
/// completed merely because a settlement record exists.
class SettlementRecordModel {
  /// Unique identifier for this settlement transaction (for example `STL-001`).
  final String settlementId;

  /// Parent return record identifier (`ReturnRecordModel.returnId`).
  final String returnId;

  /// Return direction ([ReturnType.sales] or [ReturnType.purchase]), used to
  /// validate allowed settlement methods.
  final ReturnType returnType;

  /// Financial channel used for this settlement transaction.
  ///
  /// Must be permitted for [returnType] according to
  /// [SettlementMethodX.isAllowedFor].
  final SettlementMethod method;

  /// Positive transaction value in integer paise (`100 paise = ₹1`, `> 0`).
  final int amountPaise;

  /// Optional transaction, NEFT/UPI, credit-note, or debit-note reference.
  final String? referenceNumber;

  /// When this settlement transaction took effect.
  final DateTime settledAt;

  /// When this settlement record was logged (`>= settledAt`).
  final DateTime createdAt;

  /// Optional user or role that recorded this settlement.
  final String? recordedBy;

  /// Optional remarks about this settlement transaction.
  final String? notes;

  /// Optional idempotency token used by the service layer to prevent
  /// duplicate settlement processing.
  final String? clientRequestId;

  /// Creates a validated [SettlementRecordModel].
  SettlementRecordModel({
    required String settlementId,
    required String returnId,
    required this.returnType,
    required this.method,
    required this.amountPaise,
    String? referenceNumber,
    required this.settledAt,
    required this.createdAt,
    String? recordedBy,
    String? notes,
    String? clientRequestId,
  }) : settlementId = _requireNonEmpty(settlementId, 'settlementId'),
       returnId = _requireNonEmpty(returnId, 'returnId'),
       referenceNumber = _normalizeOptional(referenceNumber),
       recordedBy = _normalizeOptional(recordedBy),
       notes = _normalizeOptional(notes),
       clientRequestId = _normalizeOptional(clientRequestId) {
    if (amountPaise <= 0) {
      throw ArgumentError.value(
        amountPaise,
        'amountPaise',
        'Settlement amount in paise must be greater than zero.',
      );
    }

    if (!method.isAllowedFor(returnType)) {
      throw ArgumentError.value(
        method,
        'method',
        'Settlement method ${method.label} is not allowed for '
            '${returnType.label}.',
      );
    }

    if (createdAt.isBefore(settledAt)) {
      throw ArgumentError(
        'createdAt ($createdAt) cannot be earlier than settledAt ($settledAt).',
      );
    }
  }

  /// Display-only decimal rupee value (`amountPaise / 100`).
  double get amountRupees => amountPaise / 100;

  /// Returns a validated copy with updated fields.
  SettlementRecordModel copyWith({
    String? settlementId,
    String? returnId,
    ReturnType? returnType,
    SettlementMethod? method,
    int? amountPaise,
    String? referenceNumber,
    bool clearReferenceNumber = false,
    DateTime? settledAt,
    DateTime? createdAt,
    String? recordedBy,
    bool clearRecordedBy = false,
    String? notes,
    bool clearNotes = false,
    String? clientRequestId,
    bool clearClientRequestId = false,
  }) {
    return SettlementRecordModel(
      settlementId: settlementId ?? this.settlementId,
      returnId: returnId ?? this.returnId,
      returnType: returnType ?? this.returnType,
      method: method ?? this.method,
      amountPaise: amountPaise ?? this.amountPaise,
      referenceNumber: clearReferenceNumber
          ? null
          : (referenceNumber ?? this.referenceNumber),
      settledAt: settledAt ?? this.settledAt,
      createdAt: createdAt ?? this.createdAt,
      recordedBy: clearRecordedBy ? null : (recordedBy ?? this.recordedBy),
      notes: clearNotes ? null : (notes ?? this.notes),
      clientRequestId: clearClientRequestId
          ? null
          : (clientRequestId ?? this.clientRequestId),
    );
  }

  /// Serializes this settlement record to a JSON-compatible map.
  Map<String, Object?> toJson() => {
    'settlementId': settlementId,
    'returnId': returnId,
    'returnType': returnType.name,
    'method': method.name,
    'amountPaise': amountPaise,
    'referenceNumber': referenceNumber,
    'settledAt': settledAt.toIso8601String(),
    'createdAt': createdAt.toIso8601String(),
    'recordedBy': recordedBy,
    'notes': notes,
    'clientRequestId': clientRequestId,
  };

  /// Reconstructs a validated [SettlementRecordModel] from a JSON map.
  factory SettlementRecordModel.fromJson(Map<String, Object?> json) {
    return SettlementRecordModel(
      settlementId: _readRequiredString(json, 'settlementId'),
      returnId: _readRequiredString(json, 'returnId'),
      returnType: _readRequiredEnum(json, 'returnType', ReturnType.values),
      method: _readRequiredEnum(json, 'method', SettlementMethod.values),
      amountPaise: _readRequiredInt(json, 'amountPaise'),
      referenceNumber: _readOptionalString(json, 'referenceNumber'),
      settledAt: _readRequiredDateTime(json, 'settledAt'),
      createdAt: _readRequiredDateTime(json, 'createdAt'),
      recordedBy: _readOptionalString(json, 'recordedBy'),
      notes: _readOptionalString(json, 'notes'),
      clientRequestId: _readOptionalString(json, 'clientRequestId'),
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
  final value = json[key];
  if (value is int) return value;
  if (value is double && value.isFinite && value == value.truncateToDouble()) {
    return value.toInt();
  }
  throw FormatException('Missing or invalid integer for "$key".');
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
