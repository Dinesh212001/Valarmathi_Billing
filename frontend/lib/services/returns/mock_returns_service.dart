import '../../data/mock/returns_mock_data.dart';
import '../../models/returns/return_enums.dart';
import '../../models/returns/return_item_model.dart';
import '../../models/returns/return_record_model.dart';
import '../../models/returns/return_source_document.dart';
import '../../models/returns/settlement_record_model.dart';
import '../../models/returns/stock_adjustment_model.dart';
import 'returns_api_service.dart';

/// Simulated in-memory backend implementing [ReturnsApiService] for the
/// Product Return Management module.
///
/// Uses a shared singleton ([MockReturnsService.instance], returned by the
/// default factory constructor) so data stays synchronized across tabs during
/// an app session, plus [MockReturnsService.isolated] for clean unit tests.
class MockReturnsService implements ReturnsApiService {
  /// Shared singleton instance used across the application session.
  static final MockReturnsService instance = MockReturnsService._();

  /// Returns the shared [MockReturnsService] singleton instance.
  factory MockReturnsService() => instance;

  /// Creates an isolated in-memory instance for testing without affecting
  /// [instance].
  MockReturnsService.isolated({
    this.simulatedDelay = Duration.zero,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    _initializeState();
  }

  MockReturnsService._()
    : simulatedDelay = const Duration(milliseconds: 80),
      _clock = DateTime.now {
    _initializeState();
  }

  /// Simulated async API latency applied to service calls.
  final Duration simulatedDelay;
  final DateTime Function() _clock;

  final Map<String, ReturnSourceDocument> _sourceDocumentsById = {};
  final Map<String, ReturnRecordModel> _returnsById = {};
  final Map<String, Map<String, Map<StockCondition, int>>> _branchStockMillis =
      {};
  final Map<String, List<StockAdjustmentModel>> _stockAdjustmentsByReturnId =
      {};
  final Map<String, List<SettlementRecordModel>> _settlementsByReturnId = {};
  final Map<String, _CreateIdempotencyEntry> _createIdempotencyByKey = {};
  final Map<String, _SettlementIdempotencyEntry> _settlementIdempotencyByKey =
      {};
  final Set<String> _postedStockReturnIds = {};

  int _returnSequence = 0;
  int _adjustmentSequence = 0;
  int _settlementSequence = 0;
  int _historySequence = 0;

  static const Map<String, Map<StockCondition, int>> _openingStockTemplate = {
    'PRD-SOF-001': {
      StockCondition.resalable: 12000,
      StockCondition.damaged: 2000,
    },
    'PRD-TBL-001': {
      StockCondition.resalable: 10000,
      StockCondition.damaged: 1000,
    },
    'PRD-BED-001': {
      StockCondition.resalable: 8000,
      StockCondition.damaged: 1000,
    },
    'PRD-WRD-001': {
      StockCondition.resalable: 8000,
      StockCondition.damaged: 1000,
    },
    'PRD-CHR-001': {
      StockCondition.resalable: 40000,
      StockCondition.damaged: 4000,
    },
    'PRD-OFC-001': {
      StockCondition.resalable: 24000,
      StockCondition.damaged: 3000,
    },
    'MAT-WOD-001': {
      StockCondition.resalable: 80000,
      StockCondition.damaged: 8500,
    },
    'MAT-PLY-001': {
      StockCondition.resalable: 45001,
      StockCondition.damaged: 5001,
    },
    'MAT-FAB-001': {
      StockCondition.resalable: 60000,
      StockCondition.damaged: 6000,
    },
    'MAT-FOM-001': {
      StockCondition.resalable: 50010,
      StockCondition.damaged: 5001,
    },
    'MAT-HRD-001': {
      StockCondition.resalable: 150010,
      StockCondition.damaged: 12000,
    },
    'MAT-POL-001': {
      StockCondition.resalable: 30000,
      StockCondition.damaged: 3500,
    },
  };

  void _initializeState() {
    _sourceDocumentsById.clear();
    _returnsById.clear();
    _branchStockMillis.clear();
    _stockAdjustmentsByReturnId.clear();
    _settlementsByReturnId.clear();
    _createIdempotencyByKey.clear();
    _settlementIdempotencyByKey.clear();
    _postedStockReturnIds.clear();

    _returnSequence = 0;
    _adjustmentSequence = 0;
    _settlementSequence = 0;
    _historySequence = 0;

    for (final document in ReturnsMockData.allSourceDocuments) {
      _sourceDocumentsById[document.documentId] = document;
    }

    for (final branch in ReturnsMockData.branches) {
      final productMap = <String, Map<StockCondition, int>>{};
      for (final product in ReturnsMockData.products) {
        final seed = _openingStockTemplate[product.productId];
        productMap[product.productId] = {
          StockCondition.resalable: seed?[StockCondition.resalable] ?? 0,
          StockCondition.damaged: seed?[StockCondition.damaged] ?? 0,
        };
      }
      _branchStockMillis[branch.branchId] = productMap;
    }
  }

  Future<void> _simulateLatency() async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }
  }

  // =====================================================
  // SOURCE DOCUMENTS
  // =====================================================

  List<ReturnSourceDocument> _filterMockDocuments(
    ReturnType type, {
    String? search,
    DateTime? dateFrom,
    DateTime? dateTo,
    String? status,
  }) {
    final q = search?.trim().toLowerCase() ?? '';
    final st = status?.trim().toLowerCase() ?? '';
    return List<ReturnSourceDocument>.unmodifiable(
      _sourceDocumentsById.values.where((doc) {
        if (doc.returnType != type) return false;
        if (q.isNotEmpty &&
            !doc.documentNumber.toLowerCase().contains(q) &&
            !doc.partyName.toLowerCase().contains(q)) {
          return false;
        }
        if (dateFrom != null &&
            doc.documentDate.isBefore(
              DateTime(dateFrom.year, dateFrom.month, dateFrom.day),
            )) {
          return false;
        }
        if (dateTo != null &&
            doc.documentDate.isAfter(
              DateTime(dateTo.year, dateTo.month, dateTo.day, 23, 59, 59),
            )) {
          return false;
        }
        if (st.isNotEmpty &&
            (doc.documentStatus?.toLowerCase() ?? '') != st) {
          return false;
        }
        return true;
      }),
    );
  }

  @override
  Future<List<ReturnSourceDocument>> fetchSalesInvoices({
    String? search,
    DateTime? dateFrom,
    DateTime? dateTo,
    String? status,
  }) async {
    await _simulateLatency();
    return _filterMockDocuments(
      ReturnType.sales,
      search: search,
      dateFrom: dateFrom,
      dateTo: dateTo,
      status: status,
    );
  }

  @override
  Future<List<ReturnSourceDocument>> fetchPurchaseInvoices({
    String? search,
    DateTime? dateFrom,
    DateTime? dateTo,
    String? status,
  }) async {
    await _simulateLatency();
    return _filterMockDocuments(
      ReturnType.purchase,
      search: search,
      dateFrom: dateFrom,
      dateTo: dateTo,
      status: status,
    );
  }

  @override
  Future<ReturnSourceDocument?> fetchSourceDocumentById(
    String documentId, {
    ReturnType? returnType,
  }) async {
    await _simulateLatency();
    final id = documentId.trim();
    if (id.isEmpty) return null;
    return _sourceDocumentsById[id];
  }

  @override
  Future<Map<String, int>> fetchEligibleReturnQuantitiesMillis(
    String sourceDocumentId, {
    ReturnType? returnType,
  }) async {
    await _simulateLatency();
    final doc = _requireSourceDocument(sourceDocumentId);
    return Map<String, int>.unmodifiable(_computeEligibleQuantitiesMillis(doc));
  }

  // =====================================================
  // RETURN RECORDS
  // =====================================================

  @override
  Future<List<ReturnRecordModel>> fetchAllReturns() async {
    await _simulateLatency();
    final sorted = _returnsById.values.toList(growable: false)
      ..sort((a, b) {
        final byCreated = b.createdAt.compareTo(a.createdAt);
        if (byCreated != 0) return byCreated;
        return b.returnId.compareTo(a.returnId);
      });
    return List<ReturnRecordModel>.unmodifiable(sorted);
  }

  @override
  Future<ReturnRecordModel?> fetchReturnById(
    String returnId, {
    ReturnType? returnType,
  }) async {
    await _simulateLatency();
    final id = returnId.trim();
    if (id.isEmpty) return null;
    return _returnsById[id];
  }

  @override
  Future<ReturnRecordModel> createReturn({
    required ReturnType returnType,
    required String sourceDocumentId,
    required DateTime returnDate,
    required String reason,
    required Map<String, int> requestedQuantitiesMillisByLineId,
    String? notes,
    SettlementMethod? preferredSettlementMethod,
    String? createdBy,
    String? clientRequestId,
  }) async {
    await _simulateLatency();
    final now = _clock();

    final trimmedReason = _requireNonEmpty(reason, 'reason');
    final normalizedNotes = _normalizeOptional(notes);
    final normalizedCreatedBy = _normalizeOptional(createdBy);
    final normalizedRequestKey = _normalizeOptional(clientRequestId);
    final normalizedQuantities = _normalizeRequestedQuantities(
      requestedQuantitiesMillisByLineId,
    );

    final doc = _requireSourceDocument(sourceDocumentId);
    if (doc.returnType != returnType) {
      throw StateError(
        'Source document ${doc.documentNumber} is a ${doc.returnType.label} '
        'document and cannot be used for ${returnType.label}.',
      );
    }

    if (normalizedRequestKey != null) {
      final existingEntry = _createIdempotencyByKey[normalizedRequestKey];
      if (existingEntry != null) {
        final matches = existingEntry.matches(
          returnType: returnType,
          sourceDocumentId: doc.documentId,
          returnDate: returnDate,
          reason: trimmedReason,
          notes: normalizedNotes,
          preferredSettlementMethod: preferredSettlementMethod,
          createdBy: normalizedCreatedBy,
          requestedQuantitiesMillisByLineId: normalizedQuantities,
        );
        if (!matches) {
          throw StateError(
            'Idempotency conflict: clientRequestId "$normalizedRequestKey" '
            'was already used with a different createReturn payload.',
          );
        }
        return _returnsById[existingEntry.returnId]!;
      }
    }

    final docDay = DateTime(
      doc.documentDate.year,
      doc.documentDate.month,
      doc.documentDate.day,
    );
    final returnDay = DateTime(
      returnDate.year,
      returnDate.month,
      returnDate.day,
    );
    if (returnDay.isBefore(docDay)) {
      throw ArgumentError(
        'Return date (${returnDay.toIso8601String()}) cannot be earlier than '
        'source document date (${docDay.toIso8601String()}).',
      );
    }

    if (preferredSettlementMethod != null &&
        !preferredSettlementMethod.isAllowedFor(returnType)) {
      throw ArgumentError.value(
        preferredSettlementMethod,
        'preferredSettlementMethod',
        'Settlement method ${preferredSettlementMethod.label} is not allowed '
            'for ${returnType.label}.',
      );
    }

    final eligibleByLineId = _computeEligibleQuantitiesMillis(doc);
    final pendingItems = <ReturnItemModel>[];
    final requestedByProductMillis = <String, int>{};

    final nextReturnSeq = _returnSequence + 1;
    final nextReturnId = _formatReturnId(now.year, nextReturnSeq);
    final nextReturnNumber = _formatReturnNumber(now.year, nextReturnSeq);

    var lineIndex = 0;
    for (final entry in normalizedQuantities.entries) {
      final lineId = entry.key;
      final requestedQtyMillis = entry.value;
      final sourceLine = doc.findLineById(lineId);
      if (sourceLine == null) {
        throw ArgumentError.value(
          lineId,
          'requestedQuantitiesMillisByLineId',
          'Line "$lineId" does not belong to source document '
              '${doc.documentNumber}.',
        );
      }

      final eligibleMillis = eligibleByLineId[lineId] ?? 0;
      if (requestedQtyMillis > eligibleMillis) {
        throw StateError(
          'Requested quantity (${formatQuantityMillis(requestedQtyMillis)}) '
          'for ${sourceLine.productName} exceeds eligible return quantity '
          '(${formatQuantityMillis(eligibleMillis)}).',
        );
      }

      lineIndex++;
      pendingItems.add(
        ReturnItemModel(
          returnItemId: '$nextReturnId-L$lineIndex',
          sourceLineId: sourceLine.lineId,
          productId: sourceLine.productId,
          productName: sourceLine.productName,
          unit: sourceLine.unit,
          unitPricePaise: sourceLine.effectiveUnitPaiseFor(returnType),
          requestedQuantityMillis: requestedQtyMillis,
        ),
      );

      requestedByProductMillis[sourceLine.productId] =
          (requestedByProductMillis[sourceLine.productId] ?? 0) +
          requestedQtyMillis;
    }

    if (returnType == ReturnType.purchase) {
      _validatePurchaseStockAvailableForPending(
        branchId: doc.branchId,
        requestedByProductMillis: requestedByProductMillis,
      );
    }

    final nextHistorySeq = _historySequence + 1;
    final createdHistory = ReturnHistoryEntry(
      entryId: _formatHistoryId(nextHistorySeq),
      eventType: ReturnHistoryEventType.created,
      timestamp: now,
      actor: normalizedCreatedBy ?? 'Staff',
      note: trimmedReason,
    );

    final record = ReturnRecordModel(
      returnId: nextReturnId,
      returnNumber: nextReturnNumber,
      returnType: returnType,
      sourceDocumentId: doc.documentId,
      sourceDocumentNumber: doc.documentNumber,
      branchId: doc.branchId,
      branchName: doc.branchName,
      partyId: doc.partyId,
      partyName: doc.partyName,
      partyPhone: doc.partyPhone,
      returnDate: returnDate,
      reason: trimmedReason,
      notes: normalizedNotes,
      preferredSettlementMethod: preferredSettlementMethod,
      status: ReturnStatus.pending,
      stockMovementStatus: StockMovementStatus.pending,
      settlementStatus: SettlementStatus.pending,
      items: pendingItems,
      history: [createdHistory],
      createdAt: now,
      updatedAt: now,
      createdBy: normalizedCreatedBy,
      clientRequestId: normalizedRequestKey,
    );

    // Commit atomically after all validation and model construction succeed.
    _returnSequence = nextReturnSeq;
    _historySequence = nextHistorySeq;
    _returnsById[record.returnId] = record;
    if (normalizedRequestKey != null) {
      _createIdempotencyByKey[normalizedRequestKey] = _CreateIdempotencyEntry(
        returnId: record.returnId,
        returnType: returnType,
        sourceDocumentId: doc.documentId,
        returnDate: returnDate,
        reason: trimmedReason,
        notes: normalizedNotes,
        preferredSettlementMethod: preferredSettlementMethod,
        createdBy: normalizedCreatedBy,
        requestedQuantitiesMillisByLineId: normalizedQuantities,
      );
    }

    return record;
  }

  @override
  Future<ReturnRecordModel> approveReturn({
    required String returnId,
    required List<ReturnItemModel> approvedItems,
    required String approvedBy,
    DateTime? approvedAt,
    String? notes,
    ReturnType? returnType,
  }) async {
    await _simulateLatency();
    final now = _clock();

    final trimmedApprover = _requireNonEmpty(approvedBy, 'approvedBy');
    final existing = _requireReturn(returnId);
    if (existing.status != ReturnStatus.pending) {
      throw StateError(
        'Return ${existing.returnNumber} cannot be approved because its status '
        'is ${existing.status.label}.',
      );
    }

    final effectiveApprovedAt = approvedAt ?? now;
    _validateTimestampWithinBounds(
      timestamp: effectiveApprovedAt,
      earliest: existing.createdAt,
      latest: now,
      fieldName: 'approvedAt',
    );

    if (approvedItems.length != existing.items.length) {
      throw ArgumentError(
        'approvedItems must contain all ${existing.items.length} return lines.',
      );
    }

    final existingById = {
      for (final item in existing.items) item.returnItemId: item,
    };
    final submittedById = <String, ReturnItemModel>{};
    for (final submitted in approvedItems) {
      final original = existingById[submitted.returnItemId];
      if (original == null) {
        throw ArgumentError(
          'Unknown returnItemId "${submitted.returnItemId}" for return '
          '${existing.returnNumber}.',
        );
      }
      if (submittedById.containsKey(submitted.returnItemId)) {
        throw ArgumentError(
          'Duplicate returnItemId "${submitted.returnItemId}" in approvedItems.',
        );
      }
      if (submitted.sourceLineId != original.sourceLineId ||
          submitted.productId != original.productId ||
          submitted.productName != original.productName ||
          submitted.unit != original.unit ||
          submitted.unitPricePaise != original.unitPricePaise ||
          submitted.requestedQuantityMillis !=
              original.requestedQuantityMillis) {
        throw ArgumentError(
          'Approved item ${submitted.returnItemId} alters immutable line '
          'identity, product details (productName/unit), unit price snapshot, '
          'or requested quantity.',
        );
      }
      if (submitted.approvedQuantityMillis > 0 &&
          !submitted.isConditionInspected) {
        throw ArgumentError(
          'Condition inspection is required for approved item '
          '${submitted.productName} (${submitted.returnItemId}).',
        );
      }
      submittedById[submitted.returnItemId] = submitted;
    }

    final normalizedItems = existing.items
        .map((item) => submittedById[item.returnItemId]!)
        .toList(growable: false);

    final totalApprovedMillis = normalizedItems.fold<int>(
      0,
      (sum, item) => sum + item.approvedQuantityMillis,
    );
    if (totalApprovedMillis <= 0) {
      throw StateError(
        'At least one item must have an approved quantity greater than zero. '
        'Use rejectReturn() to reject the entire return.',
      );
    }

    final doc = _requireSourceDocument(existing.sourceDocumentId);
    final eligibleExcludingSelf = _computeEligibleQuantitiesMillis(
      doc,
      excludeReturnId: existing.returnId,
    );
    for (final item in normalizedItems) {
      final eligibleMillis = eligibleExcludingSelf[item.sourceLineId] ?? 0;
      if (item.approvedQuantityMillis > eligibleMillis) {
        throw StateError(
          'Approved quantity (${item.formattedApprovedQuantity}) for '
          '${item.productName} exceeds eligible invoice quantity '
          '(${formatQuantityMillis(eligibleMillis)}).',
        );
      }
    }

    if (existing.returnType == ReturnType.purchase) {
      _validatePurchaseStockAvailableForApproval(
        branchId: existing.branchId,
        approvedItems: normalizedItems,
        excludeReturnId: existing.returnId,
      );
    }

    final normalizedNotes = _normalizeOptional(notes);
    final nextHistorySeq = _historySequence + 1;
    final approvalHistory = ReturnHistoryEntry(
      entryId: _formatHistoryId(nextHistorySeq),
      eventType: ReturnHistoryEventType.approved,
      timestamp: effectiveApprovedAt,
      actor: trimmedApprover,
      note: normalizedNotes,
    );

    final updated = existing.copyWith(
      status: ReturnStatus.approved,
      stockMovementStatus: StockMovementStatus.pending,
      settlementStatus: SettlementStatus.pending,
      items: normalizedItems,
      history: [...existing.history, approvalHistory],
      approvedAt: effectiveApprovedAt,
      approvedBy: trimmedApprover,
      updatedAt: now,
      notes: normalizedNotes ?? existing.notes,
    );

    _historySequence = nextHistorySeq;
    _returnsById[updated.returnId] = updated;
    return updated;
  }

  @override
  Future<ReturnRecordModel> rejectReturn({
    required String returnId,
    required String rejectedBy,
    required String rejectionReason,
    DateTime? rejectedAt,
    ReturnType? returnType,
  }) async {
    await _simulateLatency();
    final now = _clock();

    final trimmedActor = _requireNonEmpty(rejectedBy, 'rejectedBy');
    final trimmedReason = _requireNonEmpty(rejectionReason, 'rejectionReason');
    final existing = _requireReturn(returnId);

    if (existing.status != ReturnStatus.pending) {
      throw StateError(
        'Return ${existing.returnNumber} cannot be rejected because its status '
        'is ${existing.status.label}.',
      );
    }
    if (_postedStockReturnIds.contains(existing.returnId) ||
        (_settlementsByReturnId[existing.returnId]?.isNotEmpty ?? false)) {
      throw StateError(
        'Return ${existing.returnNumber} already has stock or settlement '
        'transactions and cannot be rejected.',
      );
    }

    final effectiveRejectedAt = rejectedAt ?? now;
    _validateTimestampWithinBounds(
      timestamp: effectiveRejectedAt,
      earliest: existing.createdAt,
      latest: now,
      fieldName: 'rejectedAt',
    );

    final nextHistorySeq = _historySequence + 1;
    final rejectHistory = ReturnHistoryEntry(
      entryId: _formatHistoryId(nextHistorySeq),
      eventType: ReturnHistoryEventType.rejected,
      timestamp: effectiveRejectedAt,
      actor: trimmedActor,
      note: trimmedReason,
    );

    final updated = existing.copyWith(
      status: ReturnStatus.rejected,
      stockMovementStatus: StockMovementStatus.cancelled,
      settlementStatus: SettlementStatus.cancelled,
      rejectedAt: effectiveRejectedAt,
      rejectedBy: trimmedActor,
      rejectionReason: trimmedReason,
      updatedAt: now,
      history: [...existing.history, rejectHistory],
    );

    _historySequence = nextHistorySeq;
    _returnsById[updated.returnId] = updated;
    return updated;
  }

  @override
  Future<ReturnRecordModel> cancelReturn({
    required String returnId,
    required String cancelledBy,
    String? reason,
    DateTime? cancelledAt,
    ReturnType? returnType,
  }) async {
    await _simulateLatency();
    final now = _clock();

    final trimmedActor = _requireNonEmpty(cancelledBy, 'cancelledBy');
    final normalizedReason = _normalizeOptional(reason);
    final existing = _requireReturn(returnId);

    if (existing.status == ReturnStatus.rejected ||
        existing.status == ReturnStatus.cancelled ||
        existing.status == ReturnStatus.completed) {
      throw StateError(
        'Return ${existing.returnNumber} cannot be cancelled from status '
        '${existing.status.label}.',
      );
    }

    if (existing.stockMovementStatus == StockMovementStatus.completed ||
        _postedStockReturnIds.contains(existing.returnId)) {
      throw StateError(
        'Return ${existing.returnNumber} cannot be cancelled after physical '
        'stock movement has been completed.',
      );
    }

    if (existing.settlementStatus != SettlementStatus.pending ||
        (_settlementsByReturnId[existing.returnId]?.isNotEmpty ?? false)) {
      throw StateError(
        'Return ${existing.returnNumber} cannot be cancelled after financial '
        'settlement transactions have been recorded.',
      );
    }

    final earliestAllowed = existing.approvedAt ?? existing.createdAt;
    final effectiveCancelledAt = cancelledAt ?? now;
    _validateTimestampWithinBounds(
      timestamp: effectiveCancelledAt,
      earliest: earliestAllowed,
      latest: now,
      fieldName: 'cancelledAt',
    );

    final nextHistorySeq = _historySequence + 1;
    final cancelHistory = ReturnHistoryEntry(
      entryId: _formatHistoryId(nextHistorySeq),
      eventType: ReturnHistoryEventType.cancelled,
      timestamp: effectiveCancelledAt,
      actor: trimmedActor,
      note: normalizedReason,
    );

    final updated = existing.copyWith(
      status: ReturnStatus.cancelled,
      stockMovementStatus: StockMovementStatus.cancelled,
      settlementStatus: SettlementStatus.cancelled,
      updatedAt: now,
      history: [...existing.history, cancelHistory],
    );

    _historySequence = nextHistorySeq;
    _returnsById[updated.returnId] = updated;
    return updated;
  }

  @override
  Future<ReturnRecordModel> completeReturn({
    required String returnId,
    String? notes,
    ReturnType? returnType,
  }) async {
    await _simulateLatency();
    final existing = _requireReturn(returnId);
    if (existing.status == ReturnStatus.completed) {
      return existing;
    }
    if (existing.status != ReturnStatus.approved) {
      throw StateError(
        'Cannot complete ${existing.returnNumber} because its status is '
        '${existing.status.label}.',
      );
    }
    if (existing.stockMovementStatus != StockMovementStatus.completed ||
        existing.settlementStatus != SettlementStatus.completed) {
      throw StateError(
        'Cannot complete ${existing.returnNumber} before stock movement and '
        'financial settlement are both completed.',
      );
    }

    final now = _clock();
    final nextHistorySeq = _historySequence + 1;
    final updated = existing.copyWith(
      status: ReturnStatus.completed,
      completedAt: now,
      updatedAt: now,
      history: [
        ...existing.history,
        ReturnHistoryEntry(
          entryId: 'HIS-$nextHistorySeq',
          eventType: ReturnHistoryEventType.completed,
          timestamp: now,
          actor: 'System',
          note: _normalizeOptional(notes) ??
              'Stock movement and full settlement completed',
        ),
      ],
    );
    _historySequence = nextHistorySeq;
    _returnsById[updated.returnId] = updated;
    return updated;
  }

  // =====================================================
  // PHYSICAL STOCK WORKFLOW
  // =====================================================

  @override
  Future<ReturnRecordModel> recordSalesReturnReceipt({
    required String returnId,
    required String receivedBy,
    DateTime? receivedAt,
    String? reference,
  }) async {
    await _simulateLatency();
    final now = _clock();

    final trimmedActor = _requireNonEmpty(receivedBy, 'receivedBy');
    final normalizedRef = _normalizeOptional(reference);
    final existing = _requireReturn(returnId);

    if (existing.returnType != ReturnType.sales) {
      throw StateError(
        'recordSalesReturnReceipt applies only to Sales Returns, not '
        '${existing.returnNumber} (${existing.returnType.label}).',
      );
    }
    if (existing.status != ReturnStatus.approved) {
      throw StateError(
        'Sales Return ${existing.returnNumber} must be Approved before '
        'recording physical receipt (current status: ${existing.status.label}).',
      );
    }
    if (existing.stockMovementStatus != StockMovementStatus.pending ||
        _postedStockReturnIds.contains(existing.returnId)) {
      throw StateError(
        'Physical stock movement for ${existing.returnNumber} has already '
        'been recorded or voided.',
      );
    }

    final effectiveReceivedAt = receivedAt ?? now;
    _validateTimestampWithinBounds(
      timestamp: effectiveReceivedAt,
      earliest: existing.approvedAt ?? existing.createdAt,
      latest: now,
      fieldName: 'receivedAt',
    );

    final buildResult = _buildStockAdjustmentsForReturn(
      record: existing,
      direction: StockMovementDirection.stockIn,
      occurredAt: effectiveReceivedAt,
      createdAt: now,
      actor: trimmedActor,
      reference: normalizedRef,
    );

    final completionResult = _buildCompletionTransition(
      record: existing,
      nextStockMovementStatus: StockMovementStatus.completed,
      nextSettlementStatus: existing.settlementStatus,
      eventEntry: ReturnHistoryEntry(
        entryId: _formatHistoryId(_historySequence + 1),
        eventType: ReturnHistoryEventType.stockUpdated,
        timestamp: effectiveReceivedAt,
        actor: trimmedActor,
        note: normalizedRef ?? 'Physical return receipt recorded',
      ),
      actor: trimmedActor,
      now: now,
    );

    final updatedRecord = existing.copyWith(
      status: completionResult.status,
      stockMovementStatus: StockMovementStatus.completed,
      completedAt: completionResult.completedAt,
      updatedAt: now,
      history: completionResult.history,
    );

    // Commit atomically.
    for (final entry in buildResult.bucketTotalsMillis.entries) {
      _adjustPhysicalStock(
        branchId: entry.key.branchId,
        productId: entry.key.productId,
        condition: entry.key.condition,
        deltaMillis: entry.value,
      );
    }
    _adjustmentSequence = buildResult.nextAdjustmentSequence;
    _historySequence = completionResult.nextHistorySequence;
    _postedStockReturnIds.add(existing.returnId);
    _stockAdjustmentsByReturnId[existing.returnId] = List.unmodifiable(
      buildResult.adjustments,
    );
    _returnsById[updatedRecord.returnId] = updatedRecord;

    return updatedRecord;
  }

  @override
  Future<ReturnRecordModel> preparePurchaseReturnDispatch({
    required String returnId,
    required String preparedBy,
    String? dispatchCarrier,
    String? dispatchReference,
    DateTime? preparedAt,
    String? notes,
  }) async {
    await _simulateLatency();
    final now = _clock();

    final trimmedActor = _requireNonEmpty(preparedBy, 'preparedBy');
    final normalizedCarrier = _normalizeOptional(dispatchCarrier);
    final normalizedRef = _normalizeOptional(dispatchReference);
    final normalizedNotes = _normalizeOptional(notes);
    final existing = _requireReturn(returnId);

    if (existing.returnType != ReturnType.purchase) {
      throw StateError(
        'preparePurchaseReturnDispatch applies only to Purchase Returns, not '
        '${existing.returnNumber} (${existing.returnType.label}).',
      );
    }
    if (existing.status != ReturnStatus.approved) {
      throw StateError(
        'Purchase Return ${existing.returnNumber} must be Approved before '
        'preparing dispatch (current status: ${existing.status.label}).',
      );
    }
    if (existing.stockMovementStatus != StockMovementStatus.pending) {
      throw StateError(
        'Purchase Return ${existing.returnNumber} is not awaiting dispatch '
        'preparation (stock movement status: '
        '${existing.stockMovementStatus.label}).',
      );
    }

    final effectivePreparedAt = preparedAt ?? now;
    _validateTimestampWithinBounds(
      timestamp: effectivePreparedAt,
      earliest: existing.approvedAt ?? existing.createdAt,
      latest: now,
      fieldName: 'preparedAt',
    );

    final historyNoteParts = <String>[
      if (normalizedCarrier != null) 'Carrier: $normalizedCarrier',
      if (normalizedRef != null) 'Ref: $normalizedRef',
      ?normalizedNotes,
    ];

    final nextHistorySeq = _historySequence + 1;
    final prepHistory = ReturnHistoryEntry(
      entryId: _formatHistoryId(nextHistorySeq),
      eventType: ReturnHistoryEventType.preparedForDispatch,
      timestamp: effectivePreparedAt,
      actor: trimmedActor,
      note: historyNoteParts.isEmpty ? null : historyNoteParts.join(' | '),
    );

    final updated = existing.copyWith(
      stockMovementStatus: StockMovementStatus.readyForDispatch,
      dispatchCarrier: normalizedCarrier ?? existing.dispatchCarrier,
      dispatchReference: normalizedRef ?? existing.dispatchReference,
      notes: normalizedNotes ?? existing.notes,
      updatedAt: now,
      history: [...existing.history, prepHistory],
    );

    _historySequence = nextHistorySeq;
    _returnsById[updated.returnId] = updated;
    return updated;
  }

  @override
  Future<ReturnRecordModel> markPurchaseReturnDispatched({
    required String returnId,
    required String dispatchedBy,
    String? dispatchCarrier,
    String? dispatchReference,
    DateTime? dispatchedAt,
  }) async {
    await _simulateLatency();
    final now = _clock();

    final trimmedActor = _requireNonEmpty(dispatchedBy, 'dispatchedBy');
    final normalizedCarrier = _normalizeOptional(dispatchCarrier);
    final normalizedRef = _normalizeOptional(dispatchReference);
    final existing = _requireReturn(returnId);

    if (existing.returnType != ReturnType.purchase) {
      throw StateError(
        'markPurchaseReturnDispatched applies only to Purchase Returns, not '
        '${existing.returnNumber} (${existing.returnType.label}).',
      );
    }
    if (existing.status != ReturnStatus.approved) {
      throw StateError(
        'Purchase Return ${existing.returnNumber} must be Approved before '
        'dispatch (current status: ${existing.status.label}).',
      );
    }
    if (existing.stockMovementStatus != StockMovementStatus.readyForDispatch) {
      throw StateError(
        'Purchase Return ${existing.returnNumber} must be prepared for '
        'dispatch (readyForDispatch) before marking dispatched.',
      );
    }
    if (_postedStockReturnIds.contains(existing.returnId) ||
        (_stockAdjustmentsByReturnId[existing.returnId]?.isNotEmpty ?? false)) {
      throw StateError(
        'Stock adjustments for ${existing.returnNumber} have already been '
        'posted.',
      );
    }

    final preparedTimestamp = _latestTimestampForEvent(
      existing.history,
      ReturnHistoryEventType.preparedForDispatch,
    );
    final earliestDispatched =
        preparedTimestamp ?? existing.approvedAt ?? existing.createdAt;
    final effectiveDispatchedAt = dispatchedAt ?? now;
    _validateTimestampWithinBounds(
      timestamp: effectiveDispatchedAt,
      earliest: earliestDispatched,
      latest: now,
      fieldName: 'dispatchedAt',
    );

    final buildResult = _buildStockAdjustmentsForReturn(
      record: existing,
      direction: StockMovementDirection.stockOut,
      occurredAt: effectiveDispatchedAt,
      createdAt: now,
      actor: trimmedActor,
      reference: normalizedRef ?? existing.dispatchReference,
    );

    // Re-check actual physical stock right before deducting inventory.
    for (final entry in buildResult.bucketTotalsMillis.entries) {
      final physicalMillis = _physicalStockMillis(
        branchId: entry.key.branchId,
        productId: entry.key.productId,
        condition: entry.key.condition,
      );
      if (entry.value > physicalMillis) {
        throw StateError(
          'Insufficient physical ${entry.key.condition.label.toLowerCase()} '
          'stock for ${entry.key.productId} at branch ${entry.key.branchId}: '
          'available ${formatQuantityMillis(physicalMillis)}, required '
          '${formatQuantityMillis(entry.value)}.',
        );
      }
    }

    final completionResult = _buildCompletionTransition(
      record: existing,
      nextStockMovementStatus: StockMovementStatus.completed,
      nextSettlementStatus: existing.settlementStatus,
      eventEntry: ReturnHistoryEntry(
        entryId: _formatHistoryId(_historySequence + 1),
        eventType: ReturnHistoryEventType.stockUpdated,
        timestamp: effectiveDispatchedAt,
        actor: trimmedActor,
        note:
            normalizedRef ??
            existing.dispatchReference ??
            'Purchase return physically dispatched',
      ),
      actor: trimmedActor,
      now: now,
    );

    final updatedRecord = existing.copyWith(
      status: completionResult.status,
      stockMovementStatus: StockMovementStatus.completed,
      dispatchCarrier: normalizedCarrier ?? existing.dispatchCarrier,
      dispatchReference: normalizedRef ?? existing.dispatchReference,
      dispatchedBy: trimmedActor,
      dispatchedAt: effectiveDispatchedAt,
      completedAt: completionResult.completedAt,
      updatedAt: now,
      history: completionResult.history,
    );

    // Commit atomically.
    for (final entry in buildResult.bucketTotalsMillis.entries) {
      _adjustPhysicalStock(
        branchId: entry.key.branchId,
        productId: entry.key.productId,
        condition: entry.key.condition,
        deltaMillis: -entry.value,
      );
    }
    _adjustmentSequence = buildResult.nextAdjustmentSequence;
    _historySequence = completionResult.nextHistorySequence;
    _postedStockReturnIds.add(existing.returnId);
    _stockAdjustmentsByReturnId[existing.returnId] = List.unmodifiable(
      buildResult.adjustments,
    );
    _returnsById[updatedRecord.returnId] = updatedRecord;

    return updatedRecord;
  }

  @override
  Future<Map<String, Map<StockCondition, int>>> fetchBranchStockBalancesMillis(
    String branchId,
  ) async {
    await _simulateLatency();
    final id = _requireNonEmpty(branchId, 'branchId');
    final branchInventory = _branchStockMillis[id];
    if (branchInventory == null) {
      throw StateError('Unknown branchId "$id".');
    }

    final snapshot = <String, Map<StockCondition, int>>{};
    for (final entry in branchInventory.entries) {
      snapshot[entry.key] = Map<StockCondition, int>.unmodifiable({
        StockCondition.resalable: entry.value[StockCondition.resalable] ?? 0,
        StockCondition.damaged: entry.value[StockCondition.damaged] ?? 0,
      });
    }
    return Map<String, Map<StockCondition, int>>.unmodifiable(snapshot);
  }

  @override
  Future<List<StockAdjustmentModel>> fetchStockAdjustmentsForReturn(
    String returnId, {
    ReturnType? returnType,
  }) async {
    await _simulateLatency();
    final existing = _requireReturn(returnId);
    return List<StockAdjustmentModel>.unmodifiable(
      _stockAdjustmentsByReturnId[existing.returnId] ?? const [],
    );
  }

  // =====================================================
  // FINANCIAL SETTLEMENT
  // =====================================================

  @override
  Future<SettlementRecordModel> recordSettlement({
    required String returnId,
    required SettlementMethod method,
    required int amountPaise,
    String? referenceNumber,
    DateTime? settledAt,
    String? recordedBy,
    String? notes,
    String? clientRequestId,
    ReturnType? returnType,
  }) async {
    await _simulateLatency();
    final now = _clock();

    final trimmedReturnId = _requireNonEmpty(returnId, 'returnId');
    final normalizedRef = _normalizeOptional(referenceNumber);
    final normalizedActor = _normalizeOptional(recordedBy);
    final normalizedNotes = _normalizeOptional(notes);
    final normalizedRequestKey = _normalizeOptional(clientRequestId);

    if (amountPaise <= 0) {
      throw ArgumentError.value(
        amountPaise,
        'amountPaise',
        'Settlement amount in paise must be greater than zero.',
      );
    }

    if (normalizedRequestKey != null) {
      final existingEntry = _settlementIdempotencyByKey[normalizedRequestKey];
      if (existingEntry != null) {
        final matches = existingEntry.matches(
          returnId: trimmedReturnId,
          method: method,
          amountPaise: amountPaise,
          referenceNumber: normalizedRef,
          explicitSettledAt: settledAt,
          recordedBy: normalizedActor,
          notes: normalizedNotes,
        );
        if (!matches) {
          throw StateError(
            'Idempotency conflict: clientRequestId "$normalizedRequestKey" '
            'was already used with a different recordSettlement payload.',
          );
        }
        return existingEntry.settlement;
      }
    }

    final existing = _requireReturn(trimmedReturnId);
    if (existing.status != ReturnStatus.approved) {
      throw StateError(
        'Return ${existing.returnNumber} cannot accept settlements while its '
        'status is ${existing.status.label}.',
      );
    }

    if (!method.isAllowedFor(existing.returnType)) {
      throw ArgumentError.value(
        method,
        'method',
        'Settlement method ${method.label} is not allowed for '
            '${existing.returnType.label}.',
      );
    }

    if (method == SettlementMethod.productReplacement) {
      throw StateError(
        'Settlement method ${method.label} is not supported yet: physical '
        'replacement fulfillment is not implemented and must not be counted as '
        'a completed financial settlement.',
      );
    }

    final effectiveSettledAt = settledAt ?? now;
    _validateTimestampWithinBounds(
      timestamp: effectiveSettledAt,
      earliest: existing.approvedAt ?? existing.createdAt,
      latest: now,
      fieldName: 'settledAt',
    );

    final existingSettlements =
        _settlementsByReturnId[existing.returnId] ?? const [];
    final settledSoFarPaise = existingSettlements.fold<int>(
      0,
      (sum, entry) => sum + entry.amountPaise,
    );
    final outstandingPaise =
        existing.totalApprovedAmountPaise - settledSoFarPaise;

    if (amountPaise > outstandingPaise) {
      throw StateError(
        'Settlement amount ($amountPaise paise) exceeds outstanding balance '
        '($outstandingPaise paise) for ${existing.returnNumber}.',
      );
    }

    final nextSettlementSeq = _settlementSequence + 1;
    final settlement = SettlementRecordModel(
      settlementId: _formatSettlementId(nextSettlementSeq),
      returnId: existing.returnId,
      returnType: existing.returnType,
      method: method,
      amountPaise: amountPaise,
      referenceNumber: normalizedRef,
      settledAt: effectiveSettledAt,
      createdAt: now,
      recordedBy: normalizedActor,
      notes: normalizedNotes,
      clientRequestId: normalizedRequestKey,
    );

    final newTotalSettledPaise = settledSoFarPaise + amountPaise;
    final newSettlementStatus =
        newTotalSettledPaise == existing.totalApprovedAmountPaise
        ? SettlementStatus.completed
        : SettlementStatus.partial;

    final actorLabel = normalizedActor ?? 'Accounts';
    final completionResult = _buildCompletionTransition(
      record: existing,
      nextStockMovementStatus: existing.stockMovementStatus,
      nextSettlementStatus: newSettlementStatus,
      eventEntry: ReturnHistoryEntry(
        entryId: _formatHistoryId(_historySequence + 1),
        eventType: ReturnHistoryEventType.settlementRecorded,
        timestamp: effectiveSettledAt,
        actor: actorLabel,
        note:
            normalizedRef ??
            '${method.label}: ${_formatRupeesFromPaise(amountPaise)}',
      ),
      actor: actorLabel,
      now: now,
    );

    final updatedRecord = existing.copyWith(
      status: completionResult.status,
      settlementStatus: newSettlementStatus,
      completedAt: completionResult.completedAt,
      updatedAt: now,
      history: completionResult.history,
    );

    // Commit atomically.
    _settlementSequence = nextSettlementSeq;
    _historySequence = completionResult.nextHistorySequence;
    _settlementsByReturnId[existing.returnId] = List.unmodifiable([
      ...existingSettlements,
      settlement,
    ]);
    if (normalizedRequestKey != null) {
      _settlementIdempotencyByKey[normalizedRequestKey] =
          _SettlementIdempotencyEntry(
            returnId: existing.returnId,
            method: method,
            amountPaise: amountPaise,
            referenceNumber: normalizedRef,
            explicitSettledAt: settledAt,
            recordedBy: normalizedActor,
            notes: normalizedNotes,
            settlement: settlement,
          );
    }
    _returnsById[updatedRecord.returnId] = updatedRecord;

    return settlement;
  }

  @override
  Future<List<SettlementRecordModel>> fetchSettlementsForReturn(
    String returnId, {
    ReturnType? returnType,
  }) async {
    await _simulateLatency();
    final existing = _requireReturn(returnId);
    return List<SettlementRecordModel>.unmodifiable(
      _settlementsByReturnId[existing.returnId] ?? const [],
    );
  }

  @override
  Future<int> fetchOutstandingSettlementPaise(
    String returnId, {
    ReturnType? returnType,
  }) async {
    await _simulateLatency();
    final existing = _requireReturn(returnId);
    if (existing.status == ReturnStatus.pending ||
        existing.status == ReturnStatus.rejected ||
        existing.status == ReturnStatus.cancelled) {
      return 0;
    }

    final settledPaise = (_settlementsByReturnId[existing.returnId] ?? const [])
        .fold<int>(0, (sum, entry) => sum + entry.amountPaise);
    final outstanding = existing.totalApprovedAmountPaise - settledPaise;
    return outstanding < 0 ? 0 : outstanding;
  }

  // =====================================================
  // PRIVATE VALIDATION & RESERVATION HELPERS
  // =====================================================

  ReturnSourceDocument _requireSourceDocument(String documentId) {
    final id = _requireNonEmpty(documentId, 'sourceDocumentId');
    final doc = _sourceDocumentsById[id];
    if (doc == null) {
      throw StateError('Source document "$id" was not found.');
    }
    return doc;
  }

  ReturnRecordModel _requireReturn(String returnId) {
    final id = _requireNonEmpty(returnId, 'returnId');
    final record = _returnsById[id];
    if (record == null) {
      throw StateError('Return record "$id" was not found.');
    }
    return record;
  }

  Map<String, int> _computeEligibleQuantitiesMillis(
    ReturnSourceDocument doc, {
    String? excludeReturnId,
  }) {
    final eligible = <String, int>{
      for (final line in doc.items) line.lineId: line.originalQuantityMillis,
    };

    for (final record in _returnsById.values) {
      if (record.sourceDocumentId != doc.documentId) continue;
      if (excludeReturnId != null && record.returnId == excludeReturnId) {
        continue;
      }
      if (!record.status.reservesEligibility) continue;

      for (final item in record.items) {
        final consumedMillis = record.status == ReturnStatus.pending
            ? item.requestedQuantityMillis
            : item.approvedQuantityMillis;
        if (consumedMillis <= 0) continue;

        final remaining = (eligible[item.sourceLineId] ?? 0) - consumedMillis;
        eligible[item.sourceLineId] = remaining < 0 ? 0 : remaining;
      }
    }

    return eligible;
  }

  _PurchaseReservations _computePurchaseReservations({
    required String branchId,
    String? excludeReturnId,
  }) {
    final reservedResalable = <String, int>{};
    final reservedDamaged = <String, int>{};
    final pendingUninspected = <String, int>{};

    for (final record in _returnsById.values) {
      if (record.returnType != ReturnType.purchase) continue;
      if (record.branchId != branchId) continue;
      if (excludeReturnId != null && record.returnId == excludeReturnId) {
        continue;
      }

      if (record.status == ReturnStatus.pending) {
        for (final item in record.items) {
          if (item.requestedQuantityMillis <= 0) continue;
          pendingUninspected[item.productId] =
              (pendingUninspected[item.productId] ?? 0) +
              item.requestedQuantityMillis;
        }
      } else if (record.status == ReturnStatus.approved &&
          record.stockMovementStatus != StockMovementStatus.completed) {
        for (final item in record.items) {
          if (item.resalableQuantityMillis > 0) {
            reservedResalable[item.productId] =
                (reservedResalable[item.productId] ?? 0) +
                item.resalableQuantityMillis;
          }
          if (item.damagedQuantityMillis > 0) {
            reservedDamaged[item.productId] =
                (reservedDamaged[item.productId] ?? 0) +
                item.damagedQuantityMillis;
          }
        }
      }
    }

    return _PurchaseReservations(
      reservedResalableByProduct: reservedResalable,
      reservedDamagedByProduct: reservedDamaged,
      pendingUninspectedByProduct: pendingUninspected,
    );
  }

  void _validatePurchaseStockAvailableForPending({
    required String branchId,
    required Map<String, int> requestedByProductMillis,
  }) {
    if (_branchStockMillis[branchId] == null) {
      throw StateError('Unknown branchId "$branchId".');
    }

    final reservations = _computePurchaseReservations(branchId: branchId);
    for (final entry in requestedByProductMillis.entries) {
      final productId = entry.key;
      final requestedMillis = entry.value;

      final availableResalable =
          _physicalStockMillis(
            branchId: branchId,
            productId: productId,
            condition: StockCondition.resalable,
          ) -
          (reservations.reservedResalableByProduct[productId] ?? 0);

      final availableDamaged =
          _physicalStockMillis(
            branchId: branchId,
            productId: productId,
            condition: StockCondition.damaged,
          ) -
          (reservations.reservedDamagedByProduct[productId] ?? 0);

      final pendingMillis =
          reservations.pendingUninspectedByProduct[productId] ?? 0;

      final availableCombined =
          (availableResalable < 0 ? 0 : availableResalable) +
          (availableDamaged < 0 ? 0 : availableDamaged) -
          pendingMillis;

      if (requestedMillis > availableCombined) {
        throw StateError(
          'Insufficient available stock for $productId at branch $branchId '
          '(available after active reservations: '
          '${formatQuantityMillis(availableCombined < 0 ? 0 : availableCombined)}, '
          'requested: ${formatQuantityMillis(requestedMillis)}).',
        );
      }
    }
  }

  void _validatePurchaseStockAvailableForApproval({
    required String branchId,
    required List<ReturnItemModel> approvedItems,
    required String excludeReturnId,
  }) {
    if (_branchStockMillis[branchId] == null) {
      throw StateError('Unknown branchId "$branchId".');
    }

    final reservations = _computePurchaseReservations(
      branchId: branchId,
      excludeReturnId: excludeReturnId,
    );

    final reqResalableByProduct = <String, int>{};
    final reqDamagedByProduct = <String, int>{};
    final products = <String>{};

    for (final item in approvedItems) {
      if (item.approvedQuantityMillis <= 0) continue;
      products.add(item.productId);
      reqResalableByProduct[item.productId] =
          (reqResalableByProduct[item.productId] ?? 0) +
          item.resalableQuantityMillis;
      reqDamagedByProduct[item.productId] =
          (reqDamagedByProduct[item.productId] ?? 0) +
          item.damagedQuantityMillis;
    }

    for (final productId in products) {
      final reqResalable = reqResalableByProduct[productId] ?? 0;
      final reqDamaged = reqDamagedByProduct[productId] ?? 0;
      final reqTotal = reqResalable + reqDamaged;

      final availableResalable =
          _physicalStockMillis(
            branchId: branchId,
            productId: productId,
            condition: StockCondition.resalable,
          ) -
          (reservations.reservedResalableByProduct[productId] ?? 0);

      if (reqResalable > availableResalable) {
        throw StateError(
          'Insufficient available resalable stock for $productId at branch '
          '$branchId: available '
          '${formatQuantityMillis(availableResalable < 0 ? 0 : availableResalable)}, '
          'approved resalable ${formatQuantityMillis(reqResalable)}.',
        );
      }

      final availableDamaged =
          _physicalStockMillis(
            branchId: branchId,
            productId: productId,
            condition: StockCondition.damaged,
          ) -
          (reservations.reservedDamagedByProduct[productId] ?? 0);

      if (reqDamaged > availableDamaged) {
        throw StateError(
          'Insufficient available damaged stock for $productId at branch '
          '$branchId: available '
          '${formatQuantityMillis(availableDamaged < 0 ? 0 : availableDamaged)}, '
          'approved damaged ${formatQuantityMillis(reqDamaged)}.',
        );
      }

      final otherPending =
          reservations.pendingUninspectedByProduct[productId] ?? 0;
      final totalAvailableAfterPending =
          availableResalable + availableDamaged - otherPending;
      if (reqTotal > totalAvailableAfterPending) {
        throw StateError(
          'Approved quantity (${formatQuantityMillis(reqTotal)}) for '
          '$productId exceeds unreserved branch stock after pending Purchase '
          'Returns (${formatQuantityMillis(totalAvailableAfterPending < 0 ? 0 : totalAvailableAfterPending)}).',
        );
      }
    }
  }

  int _physicalStockMillis({
    required String branchId,
    required String productId,
    required StockCondition condition,
  }) {
    return _branchStockMillis[branchId]?[productId]?[condition] ?? 0;
  }

  void _adjustPhysicalStock({
    required String branchId,
    required String productId,
    required StockCondition condition,
    required int deltaMillis,
  }) {
    final branchMap = _branchStockMillis.putIfAbsent(branchId, () => {});
    final productMap = branchMap.putIfAbsent(
      productId,
      () => {StockCondition.resalable: 0, StockCondition.damaged: 0},
    );
    final updated = (productMap[condition] ?? 0) + deltaMillis;
    if (updated < 0) {
      throw StateError(
        'Stock balance underflow for $productId ($condition) at $branchId.',
      );
    }
    productMap[condition] = updated;
  }

  Map<String, int> _normalizeRequestedQuantities(Map<String, int> raw) {
    if (raw.isEmpty) {
      throw ArgumentError.value(
        raw,
        'requestedQuantitiesMillisByLineId',
        'At least one source line item must be requested for return.',
      );
    }

    final normalized = <String, int>{};
    for (final entry in raw.entries) {
      final lineId = _requireNonEmpty(
        entry.key,
        'requestedQuantitiesMillisByLineId key',
      );
      if (normalized.containsKey(lineId)) {
        throw ArgumentError.value(
          entry.key,
          'requestedQuantitiesMillisByLineId',
          'Duplicate lineId "$lineId" after trimming.',
        );
      }
      if (entry.value <= 0) {
        throw ArgumentError.value(
          entry.value,
          'requestedQuantitiesMillisByLineId[$lineId]',
          'Requested quantity must be greater than zero.',
        );
      }
      normalized[lineId] = entry.value;
    }
    return normalized;
  }

  DateTime? _latestTimestampForEvent(
    List<ReturnHistoryEntry> history,
    ReturnHistoryEventType eventType,
  ) {
    DateTime? latest;
    for (final entry in history) {
      if (entry.eventType == eventType) {
        if (latest == null || entry.timestamp.isAfter(latest)) {
          latest = entry.timestamp;
        }
      }
    }
    return latest;
  }

  void _validateTimestampWithinBounds({
    required DateTime timestamp,
    required DateTime earliest,
    required DateTime latest,
    required String fieldName,
  }) {
    if (timestamp.isBefore(earliest)) {
      throw ArgumentError(
        '$fieldName ($timestamp) cannot be earlier than $earliest.',
      );
    }
    if (timestamp.isAfter(latest)) {
      throw ArgumentError(
        '$fieldName ($timestamp) cannot be later than current service time '
        '($latest).',
      );
    }
  }

  _StockAdjustmentBuildResult _buildStockAdjustmentsForReturn({
    required ReturnRecordModel record,
    required StockMovementDirection direction,
    required DateTime occurredAt,
    required DateTime createdAt,
    required String actor,
    String? reference,
  }) {
    final adjustments = <StockAdjustmentModel>[];
    final bucketTotals = <_StockBucketKey, int>{};
    var nextAdjSeq = _adjustmentSequence;

    for (final item in record.items) {
      if (item.approvedQuantityMillis <= 0) continue;
      if (!item.isConditionInspected) {
        throw StateError(
          'Return item ${item.productName} has not completed condition '
          'inspection.',
        );
      }

      final splits = <StockCondition, int>{
        StockCondition.resalable: item.resalableQuantityMillis,
        StockCondition.damaged: item.damagedQuantityMillis,
      };
      for (final split in splits.entries) {
        if (split.value <= 0) continue;
        nextAdjSeq++;
        adjustments.add(
          StockAdjustmentModel(
            adjustmentId: _formatAdjustmentId(nextAdjSeq),
            returnId: record.returnId,
            returnItemId: item.returnItemId,
            returnType: record.returnType,
            productId: item.productId,
            productName: item.productName,
            branchId: record.branchId,
            direction: direction,
            condition: split.key,
            quantityMillis: split.value,
            occurredAt: occurredAt,
            createdAt: createdAt,
            createdBy: actor,
            reference: reference,
          ),
        );
        final key = _StockBucketKey(
          branchId: record.branchId,
          productId: item.productId,
          condition: split.key,
        );
        bucketTotals[key] = (bucketTotals[key] ?? 0) + split.value;
      }
    }

    if (adjustments.isEmpty) {
      throw StateError(
        'No positive approved quantities found to post inventory adjustments '
        'for ${record.returnNumber}.',
      );
    }

    return _StockAdjustmentBuildResult(
      adjustments: adjustments,
      bucketTotalsMillis: bucketTotals,
      nextAdjustmentSequence: nextAdjSeq,
    );
  }

  _CompletionTransition _buildCompletionTransition({
    required ReturnRecordModel record,
    required StockMovementStatus nextStockMovementStatus,
    required SettlementStatus nextSettlementStatus,
    required ReturnHistoryEntry eventEntry,
    required String actor,
    required DateTime now,
  }) {
    var nextHistSeq = _historySequence + 1;
    final updatedHistory = [...record.history, eventEntry];
    final shouldComplete =
        nextStockMovementStatus == StockMovementStatus.completed &&
        nextSettlementStatus == SettlementStatus.completed;

    if (shouldComplete) {
      nextHistSeq++;
      updatedHistory.add(
        ReturnHistoryEntry(
          entryId: _formatHistoryId(nextHistSeq),
          eventType: ReturnHistoryEventType.completed,
          timestamp: now,
          actor: actor,
          note: 'Stock movement and full settlement completed',
        ),
      );
    }

    return _CompletionTransition(
      status: shouldComplete ? ReturnStatus.completed : ReturnStatus.approved,
      completedAt: shouldComplete ? now : null,
      history: updatedHistory,
      nextHistorySequence: nextHistSeq,
    );
  }

  String _formatReturnId(int year, int seq) =>
      'RET-ID-$year-${seq.toString().padLeft(4, '0')}';

  String _formatReturnNumber(int year, int seq) =>
      'RET-$year-${seq.toString().padLeft(4, '0')}';

  String _formatAdjustmentId(int seq) =>
      'STK-${seq.toString().padLeft(4, '0')}';

  String _formatSettlementId(int seq) =>
      'STL-${seq.toString().padLeft(4, '0')}';

  String _formatHistoryId(int seq) => 'HIS-${seq.toString().padLeft(4, '0')}';

  String _formatRupeesFromPaise(int paise) {
    final rupees = paise ~/ 100;
    final rem = (paise % 100).toString().padLeft(2, '0');
    return '₹$rupees.$rem';
  }
}

class _StockAdjustmentBuildResult {
  final List<StockAdjustmentModel> adjustments;
  final Map<_StockBucketKey, int> bucketTotalsMillis;
  final int nextAdjustmentSequence;

  const _StockAdjustmentBuildResult({
    required this.adjustments,
    required this.bucketTotalsMillis,
    required this.nextAdjustmentSequence,
  });
}

class _CompletionTransition {
  final ReturnStatus status;
  final DateTime? completedAt;
  final List<ReturnHistoryEntry> history;
  final int nextHistorySequence;

  const _CompletionTransition({
    required this.status,
    required this.completedAt,
    required this.history,
    required this.nextHistorySequence,
  });
}

class _StockBucketKey {
  final String branchId;
  final String productId;
  final StockCondition condition;

  const _StockBucketKey({
    required this.branchId,
    required this.productId,
    required this.condition,
  });

  @override
  bool operator ==(Object other) =>
      other is _StockBucketKey &&
      other.branchId == branchId &&
      other.productId == productId &&
      other.condition == condition;

  @override
  int get hashCode => Object.hash(branchId, productId, condition);
}

class _PurchaseReservations {
  final Map<String, int> reservedResalableByProduct;
  final Map<String, int> reservedDamagedByProduct;
  final Map<String, int> pendingUninspectedByProduct;

  const _PurchaseReservations({
    required this.reservedResalableByProduct,
    required this.reservedDamagedByProduct,
    required this.pendingUninspectedByProduct,
  });
}

class _CreateIdempotencyEntry {
  final String returnId;
  final ReturnType returnType;
  final String sourceDocumentId;
  final DateTime returnDate;
  final String reason;
  final String? notes;
  final SettlementMethod? preferredSettlementMethod;
  final String? createdBy;
  final Map<String, int> requestedQuantitiesMillisByLineId;

  const _CreateIdempotencyEntry({
    required this.returnId,
    required this.returnType,
    required this.sourceDocumentId,
    required this.returnDate,
    required this.reason,
    required this.notes,
    required this.preferredSettlementMethod,
    required this.createdBy,
    required this.requestedQuantitiesMillisByLineId,
  });

  bool matches({
    required ReturnType returnType,
    required String sourceDocumentId,
    required DateTime returnDate,
    required String reason,
    required String? notes,
    required SettlementMethod? preferredSettlementMethod,
    required String? createdBy,
    required Map<String, int> requestedQuantitiesMillisByLineId,
  }) {
    if (this.returnType != returnType ||
        this.sourceDocumentId != sourceDocumentId ||
        !this.returnDate.isAtSameMomentAs(returnDate) ||
        this.reason != reason ||
        this.notes != notes ||
        this.preferredSettlementMethod != preferredSettlementMethod ||
        this.createdBy != createdBy ||
        this.requestedQuantitiesMillisByLineId.length !=
            requestedQuantitiesMillisByLineId.length) {
      return false;
    }

    for (final entry in this.requestedQuantitiesMillisByLineId.entries) {
      if (requestedQuantitiesMillisByLineId[entry.key] != entry.value) {
        return false;
      }
    }
    return true;
  }
}

class _SettlementIdempotencyEntry {
  final String returnId;
  final SettlementMethod method;
  final int amountPaise;
  final String? referenceNumber;
  final DateTime? explicitSettledAt;
  final String? recordedBy;
  final String? notes;
  final SettlementRecordModel settlement;

  const _SettlementIdempotencyEntry({
    required this.returnId,
    required this.method,
    required this.amountPaise,
    required this.referenceNumber,
    required this.explicitSettledAt,
    required this.recordedBy,
    required this.notes,
    required this.settlement,
  });

  bool matches({
    required String returnId,
    required SettlementMethod method,
    required int amountPaise,
    required String? referenceNumber,
    required DateTime? explicitSettledAt,
    required String? recordedBy,
    required String? notes,
  }) {
    final sameExplicitSettledAt =
        (this.explicitSettledAt == null && explicitSettledAt == null) ||
        (this.explicitSettledAt != null &&
            explicitSettledAt != null &&
            this.explicitSettledAt!.isAtSameMomentAs(explicitSettledAt));

    return this.returnId == returnId &&
        this.method == method &&
        this.amountPaise == amountPaise &&
        this.referenceNumber == referenceNumber &&
        sameExplicitSettledAt &&
        this.recordedBy == recordedBy &&
        this.notes == notes;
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
