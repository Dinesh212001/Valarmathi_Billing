import 'package:flutter/foundation.dart';

import '../../models/returns/return_enums.dart';
import '../../models/returns/return_item_model.dart';
import '../../models/returns/return_record_model.dart';
import '../../models/returns/return_source_document.dart';
import '../../models/returns/settlement_record_model.dart';
import '../../models/returns/stock_adjustment_model.dart';
import '../../repositories/returns/returns_repository.dart';

/// UI state controller for the Product Return Management module.
///
/// Communicates exclusively with [ReturnsRepository], leaving all business
/// validation, eligibility math, stock reservations, and financial rules in
/// the service layer.
class ReturnsProvider extends ChangeNotifier {
  final ReturnsRepository _repository;

  /// Creates a [ReturnsProvider] backed by [repository].
  ///
  /// Defaults to `ReturnsRepository()` (which uses the shared session
  /// `MockReturnsService.instance`).
  ReturnsProvider({ReturnsRepository? repository})
    : _repository = repository ?? ReturnsRepository();

  bool _isDisposed = false;
  int _activeLoadCount = 0;
  bool _isInitialLoading = false;
  bool _isMutating = false;
  String? _errorMessage;

  int _initialLoadToken = 0;
  int _returnsListRequestToken = 0;
  int _salesInvoicesRequestToken = 0;
  int _purchaseInvoicesRequestToken = 0;
  int _eligibleRequestToken = 0;
  int _branchStockRequestToken = 0;
  int _detailRequestToken = 0;

  List<ReturnRecordModel> _returns = const [];
  List<ReturnSourceDocument> _salesInvoices = const [];
  List<ReturnSourceDocument> _purchaseInvoices = const [];

  ReturnRecordModel? _selectedReturn;
  String? _activeSourceDocumentId;
  String? _activeBranchId;

  Map<String, int> _eligibleQuantitiesMillis = const {};
  Map<String, Map<StockCondition, int>> _branchStockBalancesMillis = const {};
  List<StockAdjustmentModel> _selectedReturnStockAdjustments = const [];
  List<SettlementRecordModel> _selectedReturnSettlements = const [];
  int _outstandingSettlementPaise = 0;

  /// Whether an asynchronous read or initial load is currently running.
  bool get isLoading => _activeLoadCount > 0;

  /// Whether an asynchronous write/workflow mutation is currently running.
  bool get isMutating => _isMutating;

  /// Whether any read or write operation is currently running.
  bool get isBusy => isLoading || _isMutating;

  /// Latest user-facing error message from a failed operation, if any.
  String? get errorMessage => _errorMessage;

  /// Unmodifiable list of return records ordered newest to oldest.
  List<ReturnRecordModel> get returns => List.unmodifiable(_returns);

  /// Unmodifiable list of returnable sales invoices.
  List<ReturnSourceDocument> get salesInvoices =>
      List.unmodifiable(_salesInvoices);

  /// Unmodifiable list of returnable purchase invoices.
  List<ReturnSourceDocument> get purchaseInvoices =>
      List.unmodifiable(_purchaseInvoices);

  /// Currently inspected return record, or `null` if none is selected.
  ReturnRecordModel? get selectedReturn => _selectedReturn;

  /// Remaining eligible quantities in milli-units keyed by `lineId` for the
  /// most recently loaded source document.
  Map<String, int> get eligibleQuantitiesMillis =>
      Map.unmodifiable(_eligibleQuantitiesMillis);

  /// Physical stock balances in milli-units keyed by `productId` and
  /// [StockCondition] for the most recently loaded branch.
  Map<String, Map<StockCondition, int>> get branchStockBalancesMillis =>
      Map.unmodifiable(_branchStockBalancesMillis);

  /// Physical stock adjustment ledger entries for [selectedReturn].
  List<StockAdjustmentModel> get selectedReturnStockAdjustments =>
      List.unmodifiable(_selectedReturnStockAdjustments);

  /// Financial settlement records logged for [selectedReturn].
  List<SettlementRecordModel> get selectedReturnSettlements =>
      List.unmodifiable(_selectedReturnSettlements);

  /// Remaining unsettled value in integer paise for [selectedReturn].
  int get outstandingSettlementPaise => _outstandingSettlementPaise;

  /// Total number of return records loaded.
  int get totalReturnsCount => _returns.length;

  /// Number of loaded Sales Returns.
  int get salesReturnsCount =>
      _returns.where((item) => item.returnType == ReturnType.sales).length;

  /// Number of loaded Purchase Returns.
  int get purchaseReturnsCount =>
      _returns.where((item) => item.returnType == ReturnType.purchase).length;

  /// Number of loaded returns awaiting approval.
  int get pendingReturnsCount =>
      _returns.where((item) => item.status == ReturnStatus.pending).length;

  /// Clears any active [errorMessage] and notifies listeners.
  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    _notifySafe();
  }

  /// Clears the currently selected return detail snapshot.
  void clearSelectedReturn() {
    _selectedReturn = null;
    _selectedReturnStockAdjustments = const [];
    _selectedReturnSettlements = const [];
    _outstandingSettlementPaise = 0;
    _notifySafe();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  void _notifySafe() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  // =====================================================
  // READ & REFRESH OPERATIONS
  // =====================================================

  /// Loads initial returns list alongside sales and purchase invoices.
  Future<void> loadInitialData() async {
    if (_isInitialLoading) return;
    _isInitialLoading = true;
    final token = ++_initialLoadToken;
    final returnsToken = ++_returnsListRequestToken;
    final salesToken = ++_salesInvoicesRequestToken;
    final purchaseToken = ++_purchaseInvoicesRequestToken;

    try {
      await _runLoad(() async {
        Object? relevantError;

        final returnsFuture = _repository
            .fetchAllReturns()
            .then<List<ReturnRecordModel>?>(
              (value) => value,
              onError: (Object error, StackTrace _) {
                if (returnsToken == _returnsListRequestToken) {
                  relevantError ??= error;
                }
                return null;
              },
            );
        final salesFuture = _repository
            .fetchSalesInvoices()
            .then<List<ReturnSourceDocument>?>(
              (value) => value,
              onError: (Object error, StackTrace _) {
                if (salesToken == _salesInvoicesRequestToken) {
                  relevantError ??= error;
                }
                return null;
              },
            );
        final purchaseFuture = _repository
            .fetchPurchaseInvoices()
            .then<List<ReturnSourceDocument>?>(
              (value) => value,
              onError: (Object error, StackTrace _) {
                if (purchaseToken == _purchaseInvoicesRequestToken) {
                  relevantError ??= error;
                }
                return null;
              },
            );

        final results = await Future.wait<Object?>([
          returnsFuture,
          salesFuture,
          purchaseFuture,
        ]);

        if (token != _initialLoadToken) return;
        final fetchedReturns = results[0] as List<ReturnRecordModel>?;
        final fetchedSales = results[1] as List<ReturnSourceDocument>?;
        final fetchedPurchases = results[2] as List<ReturnSourceDocument>?;

        if (fetchedReturns != null &&
            returnsToken == _returnsListRequestToken) {
          _returns = fetchedReturns;
        }
        if (fetchedSales != null && salesToken == _salesInvoicesRequestToken) {
          _salesInvoices = fetchedSales;
        }
        if (fetchedPurchases != null &&
            purchaseToken == _purchaseInvoicesRequestToken) {
          _purchaseInvoices = fetchedPurchases;
        }

        if (relevantError != null) {
          throw relevantError!;
        }
      }, shouldReportError: () => token == _initialLoadToken);
    } finally {
      _isInitialLoading = false;
    }
  }

  /// Reloads all return records and updates [selectedReturn] if still present.
  Future<void> refreshReturns() async {
    final token = ++_returnsListRequestToken;
    int? detailToken;
    await _runLoad(
      () async {
        final fetched = await _repository.fetchAllReturns();
        if (token != _returnsListRequestToken) return;
        _returns = fetched;
        final selectedId = _selectedReturn?.returnId;
        if (selectedId != null) {
          detailToken = ++_detailRequestToken;
          await _loadReturnDetailSnapshot(
            selectedId,
            expectedDetailToken: detailToken,
          );
        }
      },
      shouldReportError: () =>
          token == _returnsListRequestToken &&
          (detailToken == null || detailToken == _detailRequestToken),
    );
  }

  /// Fetches all returnable sales invoices.
  Future<void> fetchSalesInvoices({
    String? search,
    DateTime? dateFrom,
    DateTime? dateTo,
    String? status,
  }) async {
    final token = ++_salesInvoicesRequestToken;
    await _runLoad(() async {
      final fetched = await _repository.fetchSalesInvoices(
        search: search,
        dateFrom: dateFrom,
        dateTo: dateTo,
        status: status,
      );
      if (token != _salesInvoicesRequestToken) return;
      _salesInvoices = fetched;
    }, shouldReportError: () => token == _salesInvoicesRequestToken);
  }

  /// Fetches all returnable purchase invoices.
  Future<void> fetchPurchaseInvoices({
    String? search,
    DateTime? dateFrom,
    DateTime? dateTo,
    String? status,
  }) async {
    final token = ++_purchaseInvoicesRequestToken;
    await _runLoad(() async {
      final fetched = await _repository.fetchPurchaseInvoices(
        search: search,
        dateFrom: dateFrom,
        dateTo: dateTo,
        status: status,
      );
      if (token != _purchaseInvoicesRequestToken) return;
      _purchaseInvoices = fetched;
    }, shouldReportError: () => token == _purchaseInvoicesRequestToken);
  }

  ReturnType? _resolveReturnType(String returnId) {
    if (_selectedReturn != null && _selectedReturn!.returnId == returnId) {
      return _selectedReturn!.returnType;
    }
    for (final item in _returns) {
      if (item.returnId == returnId) return item.returnType;
    }
    return null;
  }

  ReturnType? _resolveSourceDocType(String sourceDocumentId) {
    for (final doc in _purchaseInvoices) {
      if (doc.documentId == sourceDocumentId) return ReturnType.purchase;
    }
    for (final doc in _salesInvoices) {
      if (doc.documentId == sourceDocumentId) return ReturnType.sales;
    }
    return null;
  }

  /// Fetches remaining eligible return quantities in milli-units for
  /// [sourceDocumentId].
  Future<void> fetchEligibleQuantities(
    String sourceDocumentId, {
    ReturnType? returnType,
  }) async {
    final token = ++_eligibleRequestToken;
    _activeSourceDocumentId = sourceDocumentId;
    final resolvedType = returnType ?? _resolveSourceDocType(sourceDocumentId);
    await _runLoad(() async {
      final fetched = await _repository.fetchEligibleReturnQuantitiesMillis(
        sourceDocumentId,
        returnType: resolvedType,
      );
      if (token != _eligibleRequestToken) return;
      _eligibleQuantitiesMillis = fetched;
    }, shouldReportError: () => token == _eligibleRequestToken);
  }

  /// Fetches physical stock balances in milli-units for [branchId].
  Future<void> fetchBranchStockBalances(String branchId) async {
    final token = ++_branchStockRequestToken;
    _activeBranchId = branchId;
    await _runLoad(() async {
      final fetched = await _repository.fetchBranchStockBalancesMillis(
        branchId,
      );
      if (token != _branchStockRequestToken) return;
      _branchStockBalancesMillis = fetched;
    }, shouldReportError: () => token == _branchStockRequestToken);
  }

  /// Loads full details, stock adjustments, settlements, outstanding balance,
  /// branch stock, and source-document eligibility for [returnId].
  Future<void> fetchReturnDetails(
    String returnId, {
    ReturnType? returnType,
  }) async {
    await _loadDetailsWithGuard(returnId, returnType: returnType);
  }

  /// Refreshes stock adjustments, branch stock, settlements, and outstanding
  /// settlement balance for [returnId].
  Future<void> refreshReturnOperationalData(
    String returnId, {
    ReturnType? returnType,
  }) async {
    await _loadDetailsWithGuard(returnId, returnType: returnType);
  }

  Future<void> _loadDetailsWithGuard(
    String returnId, {
    ReturnType? returnType,
  }) async {
    final token = ++_detailRequestToken;
    await _runLoad(
      () => _loadReturnDetailSnapshot(
        returnId,
        expectedDetailToken: token,
        returnType: returnType,
      ),
      shouldReportError: () => token == _detailRequestToken,
    );
  }

  // =====================================================
  // WORKFLOW MUTATIONS
  // =====================================================

  /// Submits a new Sales or Purchase return request and refreshes lists and
  /// eligibility state. Returns `null` if validation fails or another mutation is
  /// already active.
  Future<ReturnRecordModel?> createReturn({
    required ReturnType returnType,
    required String sourceDocumentId,
    required DateTime returnDate,
    required String reason,
    required Map<String, int> requestedQuantitiesMillisByLineId,
    String? notes,
    SettlementMethod? preferredSettlementMethod,
    String? createdBy,
    String? clientRequestId,
  }) {
    return _runMutation(() async {
      final created = await _repository.createReturn(
        returnType: returnType,
        sourceDocumentId: sourceDocumentId,
        returnDate: returnDate,
        reason: reason,
        requestedQuantitiesMillisByLineId: requestedQuantitiesMillisByLineId,
        notes: notes,
        preferredSettlementMethod: preferredSettlementMethod,
        createdBy: createdBy,
        clientRequestId: clientRequestId,
      );

      _activeSourceDocumentId = created.sourceDocumentId;
      _activeBranchId = created.branchId;
      await _syncAfterMutation(
        updatedRecord: created,
        refreshBranchStock: returnType == ReturnType.purchase,
        refreshEligibility: true,
      );
      return created;
    });
  }

  /// Approves a pending return with inspected line quantities and refreshes
  /// related state.
  Future<ReturnRecordModel?> approveReturn({
    required String returnId,
    required List<ReturnItemModel> approvedItems,
    required String approvedBy,
    DateTime? approvedAt,
    String? notes,
    ReturnType? returnType,
  }) {
    return _runMutation(() async {
      final updated = await _repository.approveReturn(
        returnId: returnId,
        approvedItems: approvedItems,
        approvedBy: approvedBy,
        approvedAt: approvedAt,
        notes: notes,
        returnType: returnType ?? _resolveReturnType(returnId),
      );

      await _syncAfterMutation(
        updatedRecord: updated,
        refreshBranchStock: updated.returnType == ReturnType.purchase,
        refreshEligibility: true,
      );
      return updated;
    });
  }

  /// Rejects a pending return and releases its reserved quantities.
  Future<ReturnRecordModel?> rejectReturn({
    required String returnId,
    required String rejectedBy,
    required String rejectionReason,
    DateTime? rejectedAt,
    ReturnType? returnType,
  }) {
    return _runMutation(() async {
      final updated = await _repository.rejectReturn(
        returnId: returnId,
        rejectedBy: rejectedBy,
        rejectionReason: rejectionReason,
        rejectedAt: rejectedAt,
        returnType: returnType ?? _resolveReturnType(returnId),
      );

      await _syncAfterMutation(
        updatedRecord: updated,
        refreshBranchStock: updated.returnType == ReturnType.purchase,
        refreshEligibility: true,
      );
      return updated;
    });
  }

  /// Cancels an eligible return before stock movement or settlement and
  /// releases reserved quantities.
  Future<ReturnRecordModel?> cancelReturn({
    required String returnId,
    required String cancelledBy,
    String? reason,
    DateTime? cancelledAt,
    ReturnType? returnType,
  }) {
    return _runMutation(() async {
      final updated = await _repository.cancelReturn(
        returnId: returnId,
        cancelledBy: cancelledBy,
        reason: reason,
        cancelledAt: cancelledAt,
        returnType: returnType ?? _resolveReturnType(returnId),
      );

      await _syncAfterMutation(
        updatedRecord: updated,
        refreshBranchStock: updated.returnType == ReturnType.purchase,
        refreshEligibility: true,
      );
      return updated;
    });
  }

  /// Marks an approved return with completed stock receipt and settlement as
  /// completed.
  Future<ReturnRecordModel?> completeReturn({
    required String returnId,
    String? notes,
    ReturnType? returnType,
  }) {
    return _runMutation(() async {
      final updated = await _repository.completeReturn(
        returnId: returnId,
        notes: notes,
        returnType: returnType ?? _resolveReturnType(returnId),
      );

      await _syncAfterMutation(
        updatedRecord: updated,
        refreshBranchStock: false,
        refreshEligibility: false,
      );
      return updated;
    });
  }

  /// Records physical receipt for an approved Sales Return and refreshes stock
  /// balances and adjustments.
  Future<ReturnRecordModel?> recordSalesReturnReceipt({
    required String returnId,
    required String receivedBy,
    DateTime? receivedAt,
    String? reference,
  }) {
    return _runMutation(() async {
      final updated = await _repository.recordSalesReturnReceipt(
        returnId: returnId,
        receivedBy: receivedBy,
        receivedAt: receivedAt,
        reference: reference,
      );

      await _syncAfterMutation(
        updatedRecord: updated,
        refreshBranchStock: true,
        refreshEligibility: false,
      );
      return updated;
    });
  }

  /// Marks an approved Purchase Return as ready for dispatch without reducing
  /// inventory.
  Future<ReturnRecordModel?> preparePurchaseReturnDispatch({
    required String returnId,
    required String preparedBy,
    String? dispatchCarrier,
    String? dispatchReference,
    DateTime? preparedAt,
    String? notes,
  }) {
    return _runMutation(() async {
      final updated = await _repository.preparePurchaseReturnDispatch(
        returnId: returnId,
        preparedBy: preparedBy,
        dispatchCarrier: dispatchCarrier,
        dispatchReference: dispatchReference,
        preparedAt: preparedAt,
        notes: notes,
      );

      await _syncAfterMutation(
        updatedRecord: updated,
        refreshBranchStock: false,
        refreshEligibility: false,
      );
      return updated;
    });
  }

  /// Confirms physical dispatch for a prepared Purchase Return and refreshes
  /// branch stock balances and adjustments.
  Future<ReturnRecordModel?> markPurchaseReturnDispatched({
    required String returnId,
    required String dispatchedBy,
    String? dispatchCarrier,
    String? dispatchReference,
    DateTime? dispatchedAt,
  }) {
    return _runMutation(() async {
      final updated = await _repository.markPurchaseReturnDispatched(
        returnId: returnId,
        dispatchedBy: dispatchedBy,
        dispatchCarrier: dispatchCarrier,
        dispatchReference: dispatchReference,
        dispatchedAt: dispatchedAt,
      );

      await _syncAfterMutation(
        updatedRecord: updated,
        refreshBranchStock: true,
        refreshEligibility: false,
      );
      return updated;
    });
  }

  /// Records a partial or full settlement transaction against [returnId] and
  /// refreshes settlements, outstanding amount, and parent return status.
  Future<SettlementRecordModel?> recordSettlement({
    required String returnId,
    required SettlementMethod method,
    required int amountPaise,
    String? referenceNumber,
    DateTime? settledAt,
    String? recordedBy,
    String? notes,
    String? clientRequestId,
    ReturnType? returnType,
  }) {
    return _runMutation(() async {
      final resolvedType = returnType ?? _resolveReturnType(returnId);
      final settlement = await _repository.recordSettlement(
        returnId: returnId,
        method: method,
        amountPaise: amountPaise,
        referenceNumber: referenceNumber,
        settledAt: settledAt,
        recordedBy: recordedBy,
        notes: notes,
        clientRequestId: clientRequestId,
        returnType: resolvedType,
      );

      final updatedRecord = await _repository.fetchReturnById(
        returnId,
        returnType: resolvedType,
      );
      if (updatedRecord != null) {
        await _syncAfterMutation(
          updatedRecord: updatedRecord,
          refreshBranchStock: false,
          refreshEligibility: false,
        );
      } else {
        final returnsToken = ++_returnsListRequestToken;
        final fetchedReturns = await _repository.fetchAllReturns();
        if (returnsToken == _returnsListRequestToken) {
          _returns = fetchedReturns;
        }
      }
      return settlement;
    });
  }

  // =====================================================
  // PRIVATE STATE & SYNC HELPERS
  // =====================================================

  Future<void> _runLoad(
    Future<void> Function() action, {
    required bool Function() shouldReportError,
  }) async {
    _activeLoadCount++;
    _errorMessage = null;
    _notifySafe();

    try {
      await action();
    } catch (error) {
      if (shouldReportError()) {
        _errorMessage = _formatErrorMessage(error);
      }
    } finally {
      if (_activeLoadCount > 0) {
        _activeLoadCount--;
      }
      _notifySafe();
    }
  }

  Future<T?> _runMutation<T>(Future<T> Function() action) async {
    if (_isMutating) {
      _errorMessage =
          'Another return operation is already in progress. Please wait.';
      _notifySafe();
      return null;
    }

    _isMutating = true;
    _errorMessage = null;
    _notifySafe();

    try {
      return await action();
    } catch (error) {
      _errorMessage = _formatErrorMessage(error);
      return null;
    } finally {
      _isMutating = false;
      _notifySafe();
    }
  }

  Future<void> _loadReturnDetailSnapshot(
    String returnId, {
    int? expectedDetailToken,
    ReturnType? returnType,
  }) async {
    final detailToken = expectedDetailToken ?? ++_detailRequestToken;
    final resolvedType = returnType ?? _resolveReturnType(returnId);
    final record = await _repository.fetchReturnById(
      returnId,
      returnType: resolvedType,
    );
    if (detailToken != _detailRequestToken) return;

    if (record == null) {
      _selectedReturn = null;
      _selectedReturnStockAdjustments = const [];
      _selectedReturnSettlements = const [];
      _outstandingSettlementPaise = 0;
      throw StateError('Return record "$returnId" was not found.');
    }

    _selectedReturn = record;
    _activeSourceDocumentId = record.sourceDocumentId;
    _activeBranchId = record.branchId;

    final stockToken = ++_branchStockRequestToken;
    final eligibleToken = ++_eligibleRequestToken;

    final results = await Future.wait([
      _repository.fetchStockAdjustmentsForReturn(
        record.returnId,
        returnType: record.returnType,
      ),
      _repository.fetchSettlementsForReturn(
        record.returnId,
        returnType: record.returnType,
      ),
      _repository.fetchOutstandingSettlementPaise(
        record.returnId,
        returnType: record.returnType,
      ),
      _repository.fetchBranchStockBalancesMillis(record.branchId),
      _repository.fetchEligibleReturnQuantitiesMillis(
        record.sourceDocumentId,
        returnType: record.returnType,
      ),
    ]);

    if (detailToken == _detailRequestToken) {
      _selectedReturnStockAdjustments =
          results[0] as List<StockAdjustmentModel>;
      _selectedReturnSettlements = results[1] as List<SettlementRecordModel>;
      _outstandingSettlementPaise = results[2] as int;
    }
    if (stockToken == _branchStockRequestToken) {
      _branchStockBalancesMillis =
          results[3] as Map<String, Map<StockCondition, int>>;
    }
    if (eligibleToken == _eligibleRequestToken) {
      _eligibleQuantitiesMillis = results[4] as Map<String, int>;
    }
  }

  Future<void> _syncAfterMutation({
    required ReturnRecordModel updatedRecord,
    required bool refreshBranchStock,
    required bool refreshEligibility,
  }) async {
    final shouldSyncSelected =
        _selectedReturn == null ||
        _selectedReturn!.returnId == updatedRecord.returnId;
    int? detailToken;

    if (shouldSyncSelected) {
      detailToken = ++_detailRequestToken;
      _selectedReturn = updatedRecord;
      _activeSourceDocumentId = updatedRecord.sourceDocumentId;
      _activeBranchId = updatedRecord.branchId;
    }

    final returnsToken = ++_returnsListRequestToken;
    final fetchedReturns = await _repository.fetchAllReturns();
    if (returnsToken == _returnsListRequestToken) {
      _returns = fetchedReturns;
    }

    final detailReturnId = _selectedReturn?.returnId ?? updatedRecord.returnId;
    final detailReturnType =
        _selectedReturn?.returnType ?? updatedRecord.returnType;
    if (shouldSyncSelected && detailToken == _detailRequestToken) {
      final operational = await Future.wait([
        _repository.fetchStockAdjustmentsForReturn(
          detailReturnId,
          returnType: detailReturnType,
        ),
        _repository.fetchSettlementsForReturn(
          detailReturnId,
          returnType: detailReturnType,
        ),
        _repository.fetchOutstandingSettlementPaise(
          detailReturnId,
          returnType: detailReturnType,
        ),
      ]);
      if (detailToken == _detailRequestToken) {
        _selectedReturnStockAdjustments =
            operational[0] as List<StockAdjustmentModel>;
        _selectedReturnSettlements =
            operational[1] as List<SettlementRecordModel>;
        _outstandingSettlementPaise = operational[2] as int;
      }
    }

    final eligibilityDocId = _activeSourceDocumentId;
    if (refreshEligibility && eligibilityDocId != null) {
      final eligibleToken = ++_eligibleRequestToken;
      final fetchedEligible = await _repository
          .fetchEligibleReturnQuantitiesMillis(
            eligibilityDocId,
            returnType: updatedRecord.returnType,
          );
      if (eligibleToken == _eligibleRequestToken) {
        _eligibleQuantitiesMillis = fetchedEligible;
      }
    }

    final branchId = _activeBranchId ?? updatedRecord.branchId;
    if (refreshBranchStock) {
      final stockToken = ++_branchStockRequestToken;
      final fetchedStock = await _repository.fetchBranchStockBalancesMillis(
        branchId,
      );
      if (stockToken == _branchStockRequestToken) {
        _branchStockBalancesMillis = fetchedStock;
      }
    }
  }

  String _formatErrorMessage(Object error) {
    if (error is StateError) {
      return error.message;
    }
    if (error is ArgumentError) {
      final message = error.message?.toString();
      if (message != null && message.trim().isNotEmpty) {
        return message;
      }
      return error.toString();
    }
    if (error is FormatException) {
      return error.message;
    }
    return error.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
  }
}
