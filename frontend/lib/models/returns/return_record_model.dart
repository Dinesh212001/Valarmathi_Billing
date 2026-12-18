import 'return_enums.dart';
import 'return_item_model.dart';
import 'return_source_document.dart';

/// Represents a single timestamped audit entry on a return's lifecycle timeline.
class ReturnHistoryEntry {
  /// Unique identifier for this history entry.
  final String entryId;

  /// Categorized lifecycle event from [ReturnHistoryEventType].
  final ReturnHistoryEventType eventType;

  /// When the event occurred.
  final DateTime timestamp;

  /// User or role responsible for the event (for example `Owner`, `Sales Staff`).
  final String actor;

  /// Optional contextual note (for example approval remarks or challan number).
  final String? note;

  /// Creates a validated [ReturnHistoryEntry].
  ReturnHistoryEntry({
    required String entryId,
    required this.eventType,
    required this.timestamp,
    required String actor,
    String? note,
  }) : entryId = _requireNonEmpty(entryId, 'entryId'),
       actor = _requireNonEmpty(actor, 'actor'),
       note = _normalizeOptional(note);

  /// Serializes this history entry to a JSON-compatible map.
  Map<String, Object?> toJson() => {
    'entryId': entryId,
    'eventType': eventType.name,
    'timestamp': timestamp.toIso8601String(),
    'actor': actor,
    'note': note,
  };

  /// Reconstructs a [ReturnHistoryEntry] from a JSON map.
  factory ReturnHistoryEntry.fromJson(Map<String, Object?> json) {
    final rawEvent = _readRequiredString(json, 'eventType');
    final parsedEvent = enumFromNameOrNull(
      ReturnHistoryEventType.values,
      rawEvent,
    );
    if (parsedEvent == null) {
      throw FormatException('Unsupported eventType "$rawEvent".');
    }

    final rawTimestamp = _readRequiredString(json, 'timestamp');
    final parsedTimestamp = DateTime.tryParse(rawTimestamp);
    if (parsedTimestamp == null) {
      throw FormatException('Invalid timestamp "$rawTimestamp".');
    }

    return ReturnHistoryEntry(
      entryId: _readRequiredString(json, 'entryId'),
      eventType: parsedEvent,
      timestamp: parsedTimestamp,
      actor: _readRequiredString(json, 'actor'),
      note: _readOptionalString(json, 'note'),
    );
  }
}

/// Parent ERP return record linking a [ReturnSourceDocument] to one or more
/// [ReturnItemModel] lines.
///
/// Maintains separate statuses for approval ([status]), physical inventory
/// processing ([stockMovementStatus]), and financial settlement
/// ([settlementStatus]) so approval never implies stock movement or completed
/// settlement.
class ReturnRecordModel {
  /// Stable internal identifier (for example `RET-ID-2026-0001`).
  final String returnId;

  /// Human-readable return number (for example `RET-2026-0001`).
  final String returnNumber;

  /// Whether this is a customer [ReturnType.sales] or supplier
  /// [ReturnType.purchase] return.
  final ReturnType returnType;

  /// Stable identifier of the original [ReturnSourceDocument.documentId].
  final String sourceDocumentId;

  /// Human-readable invoice or purchase number
  /// ([ReturnSourceDocument.documentNumber]).
  final String sourceDocumentNumber;

  /// Stable branch identifier where the return is processed.
  final String branchId;

  /// Optional branch display name.
  final String? branchName;

  /// Stable customer or supplier identifier ([ReturnSourceDocument.partyId]).
  final String partyId;

  /// Customer or supplier display name ([ReturnSourceDocument.partyName]).
  final String partyName;

  /// Optional customer or supplier phone number.
  final String? partyPhone;

  /// Business date of the return.
  final DateTime returnDate;

  /// Primary reason reported for the return.
  final String reason;

  /// Optional general or inspection notes.
  final String? notes;

  /// Optional preferred settlement method selected during return creation.
  final SettlementMethod? preferredSettlementMethod;

  /// Approval lifecycle status (`pending`, `approved`, `rejected`, `cancelled`,
  /// `completed`).
  final ReturnStatus status;

  /// Independent physical stock movement status.
  final StockMovementStatus stockMovementStatus;

  /// Independent financial settlement status.
  final SettlementStatus settlementStatus;

  /// Immutable list of returned line items.
  final List<ReturnItemModel> items;

  /// Immutable chronological audit history of lifecycle events.
  final List<ReturnHistoryEntry> history;

  /// Timestamp when the return was first created.
  final DateTime createdAt;

  /// Timestamp of the most recent update to this record.
  final DateTime updatedAt;

  /// Timestamp when the return was approved, if applicable.
  final DateTime? approvedAt;

  /// Timestamp when the return was rejected, if applicable.
  final DateTime? rejectedAt;

  /// Timestamp when both stock movement and full settlement completed.
  final DateTime? completedAt;

  /// Optional user/role that created the return.
  final String? createdBy;

  /// Optional user/role that approved the return.
  final String? approvedBy;

  /// Optional user/role that rejected the return.
  final String? rejectedBy;

  /// Optional reason provided when rejecting the return.
  final String? rejectionReason;

  /// Idempotency token used by the service layer to prevent duplicate submits.
  final String? clientRequestId;

  /// Carrier/transport name recorded during purchase return dispatch prep.
  final String? dispatchCarrier;

  /// Challan/tracking reference recorded during purchase return dispatch prep.
  final String? dispatchReference;

  /// User/role that confirmed physical dispatch.
  final String? dispatchedBy;

  /// Timestamp when purchase return goods were physically dispatched.
  final DateTime? dispatchedAt;

  /// Creates a validated [ReturnRecordModel].
  ReturnRecordModel({
    required String returnId,
    required String returnNumber,
    required this.returnType,
    required String sourceDocumentId,
    required String sourceDocumentNumber,
    required String branchId,
    String? branchName,
    required String partyId,
    required String partyName,
    String? partyPhone,
    required this.returnDate,
    required String reason,
    String? notes,
    this.preferredSettlementMethod,
    this.status = ReturnStatus.pending,
    this.stockMovementStatus = StockMovementStatus.pending,
    this.settlementStatus = SettlementStatus.pending,
    required List<ReturnItemModel> items,
    List<ReturnHistoryEntry> history = const [],
    required this.createdAt,
    required this.updatedAt,
    this.approvedAt,
    this.rejectedAt,
    this.completedAt,
    String? createdBy,
    String? approvedBy,
    String? rejectedBy,
    String? rejectionReason,
    String? clientRequestId,
    String? dispatchCarrier,
    String? dispatchReference,
    String? dispatchedBy,
    this.dispatchedAt,
  }) : returnId = _requireNonEmpty(returnId, 'returnId'),
       returnNumber = _requireNonEmpty(returnNumber, 'returnNumber'),
       sourceDocumentId = _requireNonEmpty(
         sourceDocumentId,
         'sourceDocumentId',
       ),
       sourceDocumentNumber = _requireNonEmpty(
         sourceDocumentNumber,
         'sourceDocumentNumber',
       ),
       branchId = _requireNonEmpty(branchId, 'branchId'),
       branchName = _normalizeOptional(branchName),
       partyId = _requireNonEmpty(partyId, 'partyId'),
       partyName = _requireNonEmpty(partyName, 'partyName'),
       partyPhone = _normalizeOptional(partyPhone),
       reason = _requireNonEmpty(reason, 'reason'),
       notes = _normalizeOptional(notes),
       createdBy = _normalizeOptional(createdBy),
       approvedBy = _normalizeOptional(approvedBy),
       rejectedBy = _normalizeOptional(rejectedBy),
       rejectionReason = _normalizeOptional(rejectionReason),
       clientRequestId = _normalizeOptional(clientRequestId),
       dispatchCarrier = _normalizeOptional(dispatchCarrier),
       dispatchReference = _normalizeOptional(dispatchReference),
       dispatchedBy = _normalizeOptional(dispatchedBy),
       items = List<ReturnItemModel>.unmodifiable(items),
       history = List<ReturnHistoryEntry>.unmodifiable(history) {
    if (this.items.isEmpty) {
      throw ArgumentError.value(
        items,
        'items',
        'Return record must contain at least one return item.',
      );
    }

    final seenItemIds = <String>{};
    for (final item in this.items) {
      if (!seenItemIds.add(item.returnItemId)) {
        throw ArgumentError.value(
          item.returnItemId,
          'items',
          'Duplicate returnItemId "${item.returnItemId}" found in return record.',
        );
      }
    }

    _validateNotBeforeCreated(updatedAt, createdAt, 'updatedAt');
    _validateNotBeforeCreated(approvedAt, createdAt, 'approvedAt');
    _validateNotBeforeCreated(rejectedAt, createdAt, 'rejectedAt');
    _validateNotBeforeCreated(completedAt, createdAt, 'completedAt');
    _validateNotBeforeCreated(dispatchedAt, createdAt, 'dispatchedAt');

    if (preferredSettlementMethod != null &&
        !preferredSettlementMethod!.isAllowedFor(returnType)) {
      throw ArgumentError.value(
        preferredSettlementMethod,
        'preferredSettlementMethod',
        'Settlement method ${preferredSettlementMethod!.label} is not allowed '
            'for ${returnType.label}.',
      );
    }

    if (status == ReturnStatus.pending &&
        (approvedAt != null || rejectedAt != null)) {
      throw ArgumentError(
        'Pending returns cannot have approvedAt or rejectedAt timestamps.',
      );
    }

    if (status == ReturnStatus.approved && rejectedAt != null) {
      throw ArgumentError(
        'Approved returns cannot have a rejectedAt timestamp.',
      );
    }

    if (status == ReturnStatus.rejected && approvedAt != null) {
      throw ArgumentError(
        'Rejected returns cannot have an approvedAt timestamp.',
      );
    }

    if ((status == ReturnStatus.rejected || status == ReturnStatus.cancelled) &&
        (stockMovementStatus == StockMovementStatus.completed ||
            settlementStatus == SettlementStatus.completed ||
            settlementStatus == SettlementStatus.partial)) {
      throw ArgumentError(
        '${status.label} returns cannot have completed stock movement or '
        'active/completed financial settlement.',
      );
    }

    if (returnType == ReturnType.purchase && dispatchedAt != null) {
      if (dispatchedBy == null) {
        throw ArgumentError(
          'dispatchedBy is required when dispatchedAt is set for a Purchase Return.',
        );
      }
      if (stockMovementStatus != StockMovementStatus.completed) {
        throw ArgumentError(
          'stockMovementStatus must be completed when dispatchedAt is set '
          'for a Purchase Return.',
        );
      }
    }

    if (status == ReturnStatus.completed &&
        (stockMovementStatus != StockMovementStatus.completed ||
            settlementStatus != SettlementStatus.completed)) {
      throw ArgumentError(
        'A return cannot have status "completed" unless both '
        'stockMovementStatus and settlementStatus are completed.',
      );
    }
  }

  /// Total requested return quantity across all lines in milli-units.
  int get totalRequestedQuantityMillis =>
      items.fold<int>(0, (sum, item) => sum + item.requestedQuantityMillis);

  /// Total approved return quantity across all lines in milli-units.
  int get totalApprovedQuantityMillis =>
      items.fold<int>(0, (sum, item) => sum + item.approvedQuantityMillis);

  /// Total requested return quantity as a decimal value.
  double get totalRequestedQuantity =>
      millisToQuantity(totalRequestedQuantityMillis);

  /// Total approved return quantity as a decimal value.
  double get totalApprovedQuantity =>
      millisToQuantity(totalApprovedQuantityMillis);

  /// Formatted total requested quantity for UI display.
  String get formattedTotalRequestedQuantity =>
      formatQuantityMillis(totalRequestedQuantityMillis);

  /// Formatted total approved quantity for UI display.
  String get formattedTotalApprovedQuantity =>
      formatQuantityMillis(totalApprovedQuantityMillis);

  /// Total requested monetary return value in integer paise.
  int get totalRequestedAmountPaise =>
      items.fold<int>(0, (sum, item) => sum + item.requestedAmountPaise);

  /// Total approved monetary return value in integer paise.
  int get totalApprovedAmountPaise =>
      items.fold<int>(0, (sum, item) => sum + item.approvedAmountPaise);

  /// Finds a [ReturnItemModel] in [items] by [returnItemId], or returns `null`.
  ReturnItemModel? findItemById(String returnItemId) {
    for (final item in items) {
      if (item.returnItemId == returnItemId) return item;
    }
    return null;
  }

  /// Returns a validated copy with updated fields.
  ReturnRecordModel copyWith({
    String? returnId,
    String? returnNumber,
    ReturnType? returnType,
    String? sourceDocumentId,
    String? sourceDocumentNumber,
    String? branchId,
    String? branchName,
    bool clearBranchName = false,
    String? partyId,
    String? partyName,
    String? partyPhone,
    bool clearPartyPhone = false,
    DateTime? returnDate,
    String? reason,
    String? notes,
    bool clearNotes = false,
    SettlementMethod? preferredSettlementMethod,
    bool clearPreferredSettlementMethod = false,
    ReturnStatus? status,
    StockMovementStatus? stockMovementStatus,
    SettlementStatus? settlementStatus,
    List<ReturnItemModel>? items,
    List<ReturnHistoryEntry>? history,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? approvedAt,
    bool clearApprovedAt = false,
    DateTime? rejectedAt,
    bool clearRejectedAt = false,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    String? createdBy,
    bool clearCreatedBy = false,
    String? approvedBy,
    bool clearApprovedBy = false,
    String? rejectedBy,
    bool clearRejectedBy = false,
    String? rejectionReason,
    bool clearRejectionReason = false,
    String? clientRequestId,
    bool clearClientRequestId = false,
    String? dispatchCarrier,
    bool clearDispatchCarrier = false,
    String? dispatchReference,
    bool clearDispatchReference = false,
    String? dispatchedBy,
    bool clearDispatchedBy = false,
    DateTime? dispatchedAt,
    bool clearDispatchedAt = false,
  }) {
    return ReturnRecordModel(
      returnId: returnId ?? this.returnId,
      returnNumber: returnNumber ?? this.returnNumber,
      returnType: returnType ?? this.returnType,
      sourceDocumentId: sourceDocumentId ?? this.sourceDocumentId,
      sourceDocumentNumber: sourceDocumentNumber ?? this.sourceDocumentNumber,
      branchId: branchId ?? this.branchId,
      branchName: clearBranchName ? null : (branchName ?? this.branchName),
      partyId: partyId ?? this.partyId,
      partyName: partyName ?? this.partyName,
      partyPhone: clearPartyPhone ? null : (partyPhone ?? this.partyPhone),
      returnDate: returnDate ?? this.returnDate,
      reason: reason ?? this.reason,
      notes: clearNotes ? null : (notes ?? this.notes),
      preferredSettlementMethod: clearPreferredSettlementMethod
          ? null
          : (preferredSettlementMethod ?? this.preferredSettlementMethod),
      status: status ?? this.status,
      stockMovementStatus: stockMovementStatus ?? this.stockMovementStatus,
      settlementStatus: settlementStatus ?? this.settlementStatus,
      items: items ?? this.items,
      history: history ?? this.history,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      approvedAt: clearApprovedAt ? null : (approvedAt ?? this.approvedAt),
      rejectedAt: clearRejectedAt ? null : (rejectedAt ?? this.rejectedAt),
      completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
      createdBy: clearCreatedBy ? null : (createdBy ?? this.createdBy),
      approvedBy: clearApprovedBy ? null : (approvedBy ?? this.approvedBy),
      rejectedBy: clearRejectedBy ? null : (rejectedBy ?? this.rejectedBy),
      rejectionReason: clearRejectionReason
          ? null
          : (rejectionReason ?? this.rejectionReason),
      clientRequestId: clearClientRequestId
          ? null
          : (clientRequestId ?? this.clientRequestId),
      dispatchCarrier: clearDispatchCarrier
          ? null
          : (dispatchCarrier ?? this.dispatchCarrier),
      dispatchReference: clearDispatchReference
          ? null
          : (dispatchReference ?? this.dispatchReference),
      dispatchedBy: clearDispatchedBy
          ? null
          : (dispatchedBy ?? this.dispatchedBy),
      dispatchedAt: clearDispatchedAt
          ? null
          : (dispatchedAt ?? this.dispatchedAt),
    );
  }

  /// Serializes this return record to a JSON-compatible map.
  Map<String, Object?> toJson() => {
    'returnId': returnId,
    'returnNumber': returnNumber,
    'returnType': returnType.name,
    'sourceDocumentId': sourceDocumentId,
    'sourceDocumentNumber': sourceDocumentNumber,
    'branchId': branchId,
    'branchName': branchName,
    'partyId': partyId,
    'partyName': partyName,
    'partyPhone': partyPhone,
    'returnDate': returnDate.toIso8601String(),
    'reason': reason,
    'notes': notes,
    'preferredSettlementMethod': preferredSettlementMethod?.name,
    'status': status.name,
    'stockMovementStatus': stockMovementStatus.name,
    'settlementStatus': settlementStatus.name,
    'items': items.map((item) => item.toJson()).toList(growable: false),
    'history': history.map((entry) => entry.toJson()).toList(growable: false),
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'approvedAt': approvedAt?.toIso8601String(),
    'rejectedAt': rejectedAt?.toIso8601String(),
    'completedAt': completedAt?.toIso8601String(),
    'createdBy': createdBy,
    'approvedBy': approvedBy,
    'rejectedBy': rejectedBy,
    'rejectionReason': rejectionReason,
    'clientRequestId': clientRequestId,
    'dispatchCarrier': dispatchCarrier,
    'dispatchReference': dispatchReference,
    'dispatchedBy': dispatchedBy,
    'dispatchedAt': dispatchedAt?.toIso8601String(),
  };

  /// Reconstructs a validated [ReturnRecordModel] from a JSON map.
  factory ReturnRecordModel.fromJson(Map<String, Object?> json) {
    final returnType = _readRequiredEnum(json, 'returnType', ReturnType.values);
    final status = _readRequiredEnum(json, 'status', ReturnStatus.values);
    final stockMovementStatus = _readRequiredEnum(
      json,
      'stockMovementStatus',
      StockMovementStatus.values,
    );
    final settlementStatus = _readRequiredEnum(
      json,
      'settlementStatus',
      SettlementStatus.values,
    );
    final preferredMethod = _readOptionalEnum(
      json,
      'preferredSettlementMethod',
      SettlementMethod.values,
    );

    final rawItems = _readRequiredList(json, 'items');
    final parsedItems = <ReturnItemModel>[];
    for (final entry in rawItems) {
      if (entry is! Map<Object?, Object?>) {
        throw const FormatException('Each return item must be a JSON object.');
      }
      parsedItems.add(ReturnItemModel.fromJson(_castStringMap(entry)));
    }

    final parsedHistory = <ReturnHistoryEntry>[];
    final rawHistory = json['history'];
    if (rawHistory != null) {
      if (rawHistory is! List<Object?>) {
        throw const FormatException('Invalid list for "history".');
      }
      for (final entry in rawHistory) {
        if (entry is! Map<Object?, Object?>) {
          throw const FormatException(
            'Each history entry must be a JSON object.',
          );
        }
        parsedHistory.add(ReturnHistoryEntry.fromJson(_castStringMap(entry)));
      }
    }

    return ReturnRecordModel(
      returnId: _readRequiredString(json, 'returnId'),
      returnNumber: _readRequiredString(json, 'returnNumber'),
      returnType: returnType,
      sourceDocumentId: _readRequiredString(json, 'sourceDocumentId'),
      sourceDocumentNumber: _readRequiredString(json, 'sourceDocumentNumber'),
      branchId: _readRequiredString(json, 'branchId'),
      branchName: _readOptionalString(json, 'branchName'),
      partyId: _readRequiredString(json, 'partyId'),
      partyName: _readRequiredString(json, 'partyName'),
      partyPhone: _readOptionalString(json, 'partyPhone'),
      returnDate: _readRequiredDateTime(json, 'returnDate'),
      reason: _readRequiredString(json, 'reason'),
      notes: _readOptionalString(json, 'notes'),
      preferredSettlementMethod: preferredMethod,
      status: status,
      stockMovementStatus: stockMovementStatus,
      settlementStatus: settlementStatus,
      items: parsedItems,
      history: parsedHistory,
      createdAt: _readRequiredDateTime(json, 'createdAt'),
      updatedAt: _readRequiredDateTime(json, 'updatedAt'),
      approvedAt: _readOptionalDateTime(json, 'approvedAt'),
      rejectedAt: _readOptionalDateTime(json, 'rejectedAt'),
      completedAt: _readOptionalDateTime(json, 'completedAt'),
      createdBy: _readOptionalString(json, 'createdBy'),
      approvedBy: _readOptionalString(json, 'approvedBy'),
      rejectedBy: _readOptionalString(json, 'rejectedBy'),
      rejectionReason: _readOptionalString(json, 'rejectionReason'),
      clientRequestId: _readOptionalString(json, 'clientRequestId'),
      dispatchCarrier: _readOptionalString(json, 'dispatchCarrier'),
      dispatchReference: _readOptionalString(json, 'dispatchReference'),
      dispatchedBy: _readOptionalString(json, 'dispatchedBy'),
      dispatchedAt: _readOptionalDateTime(json, 'dispatchedAt'),
    );
  }
}

void _validateNotBeforeCreated(
  DateTime? timestamp,
  DateTime createdAt,
  String fieldName,
) {
  if (timestamp != null && timestamp.isBefore(createdAt)) {
    throw ArgumentError(
      '$fieldName ($timestamp) cannot be earlier than createdAt ($createdAt).',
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

DateTime _readRequiredDateTime(Map<String, Object?> json, String key) {
  final raw = _readRequiredString(json, key);
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) {
    throw FormatException('Invalid DateTime "$raw" for "$key".');
  }
  return parsed;
}

DateTime? _readOptionalDateTime(Map<String, Object?> json, String key) {
  final raw = _readOptionalString(json, key);
  if (raw == null) return null;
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

T? _readOptionalEnum<T extends Enum>(
  Map<String, Object?> json,
  String key,
  Iterable<T> values,
) {
  final raw = _readOptionalString(json, key);
  if (raw == null) return null;
  final parsed = enumFromNameOrNull(values, raw);
  if (parsed == null) {
    throw FormatException('Unsupported $key "$raw".');
  }
  return parsed;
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
