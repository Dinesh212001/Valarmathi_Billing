import '../../models/returns/return_enums.dart';
import '../../models/returns/return_item_model.dart';
import '../../models/returns/return_record_model.dart';
import '../../models/returns/return_source_document.dart';
import '../../models/returns/settlement_record_model.dart';
import '../../models/returns/stock_adjustment_model.dart';

/// Abstract contract defining all asynchronous ERP backend operations for the
/// Product Return Management module.
///
/// Both the simulated in-memory backend (`MockReturnsService`) and any future
/// REST API implementation (FastAPI, Node.js, etc.) implement this interface so
/// repositories, providers, and UI screens remain decoupled from the transport
/// or storage layer.
///
/// All quantities use scaled integer milli-units (`1000` = `1.000`), and all
/// monetary values use integer paise (`100 paise = ₹1`).
///
/// Note: A typed dashboard summary method is intentionally omitted here because
/// `ReturnsDashboardSummary` does not yet exist in `lib/models/returns/`.
abstract class ReturnsApiService {
  // =====================================================
  // SOURCE DOCUMENTS
  // =====================================================

  /// Fetches all returnable sales invoices.
  Future<List<ReturnSourceDocument>> fetchSalesInvoices({
    String? search,
    DateTime? dateFrom,
    DateTime? dateTo,
    String? status,
  });

  /// Fetches all returnable purchase invoices.
  Future<List<ReturnSourceDocument>> fetchPurchaseInvoices({
    String? search,
    DateTime? dateFrom,
    DateTime? dateTo,
    String? status,
  });

  /// Fetches a single sales or purchase source document by [documentId], or
  /// returns `null` if not found.
  Future<ReturnSourceDocument?> fetchSourceDocumentById(
    String documentId, {
    ReturnType? returnType,
  });

  /// Fetches remaining eligible return quantities in integer milli-units keyed
  /// by `ReturnSourceLineItem.lineId` for [sourceDocumentId].
  Future<Map<String, int>> fetchEligibleReturnQuantitiesMillis(
    String sourceDocumentId, {
    ReturnType? returnType,
  });

  // =====================================================
  // RETURN RECORDS
  // =====================================================

  /// Fetches all return records ordered from newest to oldest.
  Future<List<ReturnRecordModel>> fetchAllReturns();

  /// Fetches a single return record by [returnId], or returns `null` if none
  /// exists.
  Future<ReturnRecordModel?> fetchReturnById(
    String returnId, {
    ReturnType? returnType,
  });

  /// Creates a new Sales or Purchase return request in `pending` status.
  ///
  /// [requestedQuantitiesMillisByLineId] maps `ReturnSourceLineItem.lineId` to
  /// the requested return quantity in integer milli-units (`> 0`).
  /// [clientRequestId] protects against duplicate submissions.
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
  });

  /// Approves a pending return with line-level approved quantities and
  /// condition inspection details ([approvedItems]).
  ///
  /// Does not automatically mark physical stock movement or settlement as
  /// completed.
  Future<ReturnRecordModel> approveReturn({
    required String returnId,
    required List<ReturnItemModel> approvedItems,
    required String approvedBy,
    DateTime? approvedAt,
    String? notes,
    ReturnType? returnType,
  });

  /// Rejects a pending return with [rejectionReason] and releases its reserved
  /// source-document quantities.
  Future<ReturnRecordModel> rejectReturn({
    required String returnId,
    required String rejectedBy,
    required String rejectionReason,
    DateTime? rejectedAt,
    ReturnType? returnType,
  });

  /// Cancels a return when cancellation is permitted and releases any reserved
  /// source-document quantities.
  Future<ReturnRecordModel> cancelReturn({
    required String returnId,
    required String cancelledBy,
    String? reason,
    DateTime? cancelledAt,
    ReturnType? returnType,
  });

  /// Marks an approved return with completed stock receipt and full settlement
  /// as `completed`.
  Future<ReturnRecordModel> completeReturn({
    required String returnId,
    String? notes,
    ReturnType? returnType,
  });

  // =====================================================
  // PHYSICAL STOCK WORKFLOW
  // =====================================================

  /// Records physical receipt for an approved Sales Return and posts the
  /// corresponding `stockIn` inventory adjustments (`resalable` and `damaged`).
  Future<ReturnRecordModel> recordSalesReturnReceipt({
    required String returnId,
    required String receivedBy,
    DateTime? receivedAt,
    String? reference,
  });

  /// Prepares an approved Purchase Return for dispatch by updating its stock
  /// movement state to `readyForDispatch` and recording carrier or challan
  /// details without deducting inventory until physical dispatch.
  Future<ReturnRecordModel> preparePurchaseReturnDispatch({
    required String returnId,
    required String preparedBy,
    String? dispatchCarrier,
    String? dispatchReference,
    DateTime? preparedAt,
    String? notes,
  });

  /// Marks an approved Purchase Return as physically dispatched and posts the
  /// corresponding `stockOut` inventory adjustments.
  Future<ReturnRecordModel> markPurchaseReturnDispatched({
    required String returnId,
    required String dispatchedBy,
    String? dispatchCarrier,
    String? dispatchReference,
    DateTime? dispatchedAt,
  });

  /// Fetches current stock balances in integer milli-units for [branchId],
  /// keyed by `productId` and broken down by [StockCondition].
  Future<Map<String, Map<StockCondition, int>>> fetchBranchStockBalancesMillis(
    String branchId,
  );

  /// Fetches all [StockAdjustmentModel] ledger entries recorded for [returnId].
  Future<List<StockAdjustmentModel>> fetchStockAdjustmentsForReturn(
    String returnId, {
    ReturnType? returnType,
  });

  // =====================================================
  // FINANCIAL SETTLEMENT
  // =====================================================

  /// Records an individual refund or supplier settlement transaction in integer
  /// paise against [returnId], supporting partial settlements.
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
  });

  /// Fetches all [SettlementRecordModel] transactions recorded for [returnId].
  Future<List<SettlementRecordModel>> fetchSettlementsForReturn(
    String returnId, {
    ReturnType? returnType,
  });

  /// Fetches the remaining unsettled amount in integer paise for [returnId].
  Future<int> fetchOutstandingSettlementPaise(
    String returnId, {
    ReturnType? returnType,
  });
}
