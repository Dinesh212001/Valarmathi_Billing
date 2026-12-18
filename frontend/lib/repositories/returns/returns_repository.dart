import '../../core/config/app_config.dart';
import '../../models/returns/return_enums.dart';
import '../../models/returns/return_item_model.dart';
import '../../models/returns/return_record_model.dart';
import '../../models/returns/return_source_document.dart';
import '../../models/returns/settlement_record_model.dart';
import '../../models/returns/stock_adjustment_model.dart';
import '../../services/returns/http_returns_api_service.dart';
import '../../services/returns/mock_returns_service.dart';
import '../../services/returns/returns_api_service.dart';

/// Repository facade mediating between state providers/UI and the underlying
/// [ReturnsApiService] transport or simulated backend.
///
/// Centralizes data-source access behind the [ReturnsApiService] abstraction so
/// providers and screens never depend directly on [MockReturnsService] or mock
/// data structures, allowing seamless replacement with a real HTTP/REST client
/// later without changing business rules or UI code.
class ReturnsRepository {
  final ReturnsApiService _apiService;

  /// Creates a [ReturnsRepository] backed by the injected [apiService].
  ///
  /// Defaults to [HttpReturnsApiService.instance] when [AppConfig.useBackend]
  /// is enabled, or [MockReturnsService.instance] in offline mock mode.
  ReturnsRepository({ReturnsApiService? apiService})
    : _apiService =
          apiService ??
          (AppConfig.useBackend
              ? HttpReturnsApiService.instance
              : MockReturnsService.instance);

  // =====================================================
  // SOURCE DOCUMENTS
  // =====================================================

  /// Fetches all returnable sales invoices from the active service.
  Future<List<ReturnSourceDocument>> fetchSalesInvoices({
    String? search,
    DateTime? dateFrom,
    DateTime? dateTo,
    String? status,
  }) => _apiService.fetchSalesInvoices(
    search: search,
    dateFrom: dateFrom,
    dateTo: dateTo,
    status: status,
  );

  /// Fetches all returnable purchase invoices from the active service.
  Future<List<ReturnSourceDocument>> fetchPurchaseInvoices({
    String? search,
    DateTime? dateFrom,
    DateTime? dateTo,
    String? status,
  }) => _apiService.fetchPurchaseInvoices(
    search: search,
    dateFrom: dateFrom,
    dateTo: dateTo,
    status: status,
  );

  /// Fetches a single sales or purchase source document by [documentId], or
  /// returns `null` if not found.
  Future<ReturnSourceDocument?> fetchSourceDocumentById(
    String documentId, {
    ReturnType? returnType,
  }) => _apiService.fetchSourceDocumentById(documentId, returnType: returnType);

  /// Fetches remaining eligible return quantities in integer milli-units keyed
  /// by `ReturnSourceLineItem.lineId` for [sourceDocumentId].
  Future<Map<String, int>> fetchEligibleReturnQuantitiesMillis(
    String sourceDocumentId, {
    ReturnType? returnType,
  }) => _apiService.fetchEligibleReturnQuantitiesMillis(
    sourceDocumentId,
    returnType: returnType,
  );

  // =====================================================
  // RETURN RECORDS
  // =====================================================

  /// Fetches all return records ordered from newest to oldest.
  Future<List<ReturnRecordModel>> fetchAllReturns() =>
      _apiService.fetchAllReturns();

  /// Fetches a single return record by [returnId], or returns `null` if none
  /// exists.
  Future<ReturnRecordModel?> fetchReturnById(
    String returnId, {
    ReturnType? returnType,
  }) => _apiService.fetchReturnById(returnId, returnType: returnType);

  /// Submits a new Sales or Purchase return request in `pending` status.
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
  }) => _apiService.createReturn(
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

  /// Approves a pending return with line-level [approvedItems] and condition
  /// inspection details.
  Future<ReturnRecordModel> approveReturn({
    required String returnId,
    required List<ReturnItemModel> approvedItems,
    required String approvedBy,
    DateTime? approvedAt,
    String? notes,
    ReturnType? returnType,
  }) => _apiService.approveReturn(
    returnId: returnId,
    approvedItems: approvedItems,
    approvedBy: approvedBy,
    approvedAt: approvedAt,
    notes: notes,
    returnType: returnType,
  );

  /// Rejects a pending return with [rejectionReason].
  Future<ReturnRecordModel> rejectReturn({
    required String returnId,
    required String rejectedBy,
    required String rejectionReason,
    DateTime? rejectedAt,
    ReturnType? returnType,
  }) => _apiService.rejectReturn(
    returnId: returnId,
    rejectedBy: rejectedBy,
    rejectionReason: rejectionReason,
    rejectedAt: rejectedAt,
    returnType: returnType,
  );

  /// Cancels an eligible return prior to physical movement or settlement.
  Future<ReturnRecordModel> cancelReturn({
    required String returnId,
    required String cancelledBy,
    String? reason,
    DateTime? cancelledAt,
    ReturnType? returnType,
  }) => _apiService.cancelReturn(
    returnId: returnId,
    cancelledBy: cancelledBy,
    reason: reason,
    cancelledAt: cancelledAt,
    returnType: returnType,
  );

  /// Marks an approved return with completed stock and settlement as completed.
  Future<ReturnRecordModel> completeReturn({
    required String returnId,
    String? notes,
    ReturnType? returnType,
  }) => _apiService.completeReturn(
    returnId: returnId,
    notes: notes,
    returnType: returnType,
  );

  // =====================================================
  // PHYSICAL STOCK WORKFLOW
  // =====================================================

  /// Records physical receipt for an approved Sales Return (`stockIn`).
  Future<ReturnRecordModel> recordSalesReturnReceipt({
    required String returnId,
    required String receivedBy,
    DateTime? receivedAt,
    String? reference,
  }) => _apiService.recordSalesReturnReceipt(
    returnId: returnId,
    receivedBy: receivedBy,
    receivedAt: receivedAt,
    reference: reference,
  );

  /// Prepares an approved Purchase Return for dispatch (`readyForDispatch`).
  Future<ReturnRecordModel> preparePurchaseReturnDispatch({
    required String returnId,
    required String preparedBy,
    String? dispatchCarrier,
    String? dispatchReference,
    DateTime? preparedAt,
    String? notes,
  }) => _apiService.preparePurchaseReturnDispatch(
    returnId: returnId,
    preparedBy: preparedBy,
    dispatchCarrier: dispatchCarrier,
    dispatchReference: dispatchReference,
    preparedAt: preparedAt,
    notes: notes,
  );

  /// Marks a prepared Purchase Return as physically dispatched (`stockOut`).
  Future<ReturnRecordModel> markPurchaseReturnDispatched({
    required String returnId,
    required String dispatchedBy,
    String? dispatchCarrier,
    String? dispatchReference,
    DateTime? dispatchedAt,
  }) => _apiService.markPurchaseReturnDispatched(
    returnId: returnId,
    dispatchedBy: dispatchedBy,
    dispatchCarrier: dispatchCarrier,
    dispatchReference: dispatchReference,
    dispatchedAt: dispatchedAt,
  );

  /// Fetches current stock balances in integer milli-units for [branchId],
  /// keyed by `productId` and broken down by [StockCondition].
  Future<Map<String, Map<StockCondition, int>>> fetchBranchStockBalancesMillis(
    String branchId,
  ) => _apiService.fetchBranchStockBalancesMillis(branchId);

  /// Fetches all [StockAdjustmentModel] ledger entries recorded for [returnId].
  Future<List<StockAdjustmentModel>> fetchStockAdjustmentsForReturn(
    String returnId, {
    ReturnType? returnType,
  }) => _apiService.fetchStockAdjustmentsForReturn(
    returnId,
    returnType: returnType,
  );

  // =====================================================
  // FINANCIAL SETTLEMENT
  // =====================================================

  /// Records an individual refund or supplier settlement transaction in integer
  /// paise against [returnId].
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
  }) => _apiService.recordSettlement(
    returnId: returnId,
    method: method,
    amountPaise: amountPaise,
    referenceNumber: referenceNumber,
    settledAt: settledAt,
    recordedBy: recordedBy,
    notes: notes,
    clientRequestId: clientRequestId,
    returnType: returnType,
  );

  /// Fetches all [SettlementRecordModel] transactions recorded for [returnId].
  Future<List<SettlementRecordModel>> fetchSettlementsForReturn(
    String returnId, {
    ReturnType? returnType,
  }) => _apiService.fetchSettlementsForReturn(
    returnId,
    returnType: returnType,
  );

  /// Fetches the remaining unsettled amount in integer paise for [returnId].
  Future<int> fetchOutstandingSettlementPaise(
    String returnId, {
    ReturnType? returnType,
  }) => _apiService.fetchOutstandingSettlementPaise(
    returnId,
    returnType: returnType,
  );
}
