import '../../core/network/api_client.dart';
import '../../models/returns/return_enums.dart';
import '../../models/returns/return_item_model.dart';
import '../../models/returns/return_record_model.dart';
import '../../models/returns/return_source_document.dart';
import '../../models/returns/settlement_record_model.dart';
import '../../models/returns/stock_adjustment_model.dart';
import 'returns_api_service.dart';

typedef ApiGetFn =
    Future<dynamic> Function(String path, {Map<String, String>? query});
typedef ApiPostFn =
    Future<dynamic> Function(String path, Map<String, dynamic> body);

/// HTTP-backed [ReturnsApiService] for both Sales Returns and Purchase Returns
/// using [ApiClient].
class HttpReturnsApiService implements ReturnsApiService {
  HttpReturnsApiService({ApiGetFn? getFn, ApiPostFn? postFn})
    : _get = getFn ?? ApiClient.instance.get,
      _post = postFn ?? ApiClient.instance.post;

  static final HttpReturnsApiService instance = HttpReturnsApiService();

  final ApiGetFn _get;
  final ApiPostFn _post;

  final Map<String, ReturnType> _sourceDocTypes = {};

  String _segment(ReturnType? returnType) =>
      returnType == ReturnType.purchase ? 'purchase' : 'sales';

  String _formatDateOnly(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Map<String, Object?> _asStringMap(dynamic value, String context) {
    if (value is Map<String, Object?>) return value;
    if (value is Map) {
      return value.map((k, v) => MapEntry(k.toString(), v));
    }
    throw FormatException('Expected JSON object for $context.');
  }

  List<dynamic> _asList(dynamic value, String context) {
    if (value is List<dynamic>) return value;
    throw FormatException('Expected JSON array for $context.');
  }

  // =====================================================
  // SOURCE DOCUMENTS
  // =====================================================

  Future<List<Map<String, Object?>>> _fetchRawEligibleDocuments(
    ReturnType returnType, {
    String? search,
    DateTime? dateFrom,
    DateTime? dateTo,
    String? status,
  }) async {
    final query = <String, String>{'limit': '100'};
    final trimmedSearch = search?.trim();
    if (trimmedSearch != null && trimmedSearch.isNotEmpty) {
      query['search'] = trimmedSearch;
    }
    if (dateFrom != null) {
      query['dateFrom'] = _formatDateOnly(dateFrom);
    }
    if (dateTo != null) {
      query['dateTo'] = _formatDateOnly(dateTo);
    }
    final trimmedStatus = status?.trim();
    if (trimmedStatus != null && trimmedStatus.isNotEmpty) {
      query['status'] = trimmedStatus;
    }
    final data = await _get(
      '/returns/${_segment(returnType)}/eligible-invoices',
      query: query,
    );
    if (data == null) return const [];
    final rawList = _asList(data, 'eligible ${returnType.name} invoices');
    final docs = rawList
        .map((entry) => _asStringMap(entry, 'eligible invoice'))
        .toList(growable: false);
    for (final doc in docs) {
      final docId = doc['documentId']?.toString();
      if (docId != null && docId.isNotEmpty) {
        _sourceDocTypes[docId] = returnType;
      }
    }
    return docs;
  }

  @override
  Future<List<ReturnSourceDocument>> fetchSalesInvoices({
    String? search,
    DateTime? dateFrom,
    DateTime? dateTo,
    String? status,
  }) async {
    final rawDocs = await _fetchRawEligibleDocuments(
      ReturnType.sales,
      search: search,
      dateFrom: dateFrom,
      dateTo: dateTo,
      status: status,
    );
    return rawDocs
        .map(ReturnSourceDocument.fromJson)
        .toList(growable: false);
  }

  @override
  Future<List<ReturnSourceDocument>> fetchPurchaseInvoices({
    String? search,
    DateTime? dateFrom,
    DateTime? dateTo,
    String? status,
  }) async {
    final rawDocs = await _fetchRawEligibleDocuments(
      ReturnType.purchase,
      search: search,
      dateFrom: dateFrom,
      dateTo: dateTo,
      status: status,
    );
    return rawDocs
        .map(ReturnSourceDocument.fromJson)
        .toList(growable: false);
  }

  @override
  Future<ReturnSourceDocument?> fetchSourceDocumentById(
    String documentId, {
    ReturnType? returnType,
  }) async {
    final targetType =
        returnType ?? _sourceDocTypes[documentId.trim()] ?? ReturnType.sales;
    final rawDocs = await _fetchRawEligibleDocuments(targetType);
    for (final raw in rawDocs) {
      if (raw['documentId']?.toString() == documentId.trim()) {
        return ReturnSourceDocument.fromJson(raw);
      }
    }
    return null;
  }

  @override
  Future<Map<String, int>> fetchEligibleReturnQuantitiesMillis(
    String sourceDocumentId, {
    ReturnType? returnType,
  }) async {
    final targetId = sourceDocumentId.trim();
    final targetType =
        returnType ?? _sourceDocTypes[targetId] ?? ReturnType.sales;
    final rawDocs = await _fetchRawEligibleDocuments(targetType);
    for (final doc in rawDocs) {
      if (doc['documentId']?.toString() != targetId) continue;
      final rawItems = doc['items'];
      if (rawItems is! List) return const {};
      final result = <String, int>{};
      for (final rawItem in rawItems) {
        final item = _asStringMap(rawItem, 'eligible invoice item');
        final lineId = item['lineId']?.toString();
        if (lineId == null || lineId.isEmpty) continue;
        final remaining = item['remainingQuantityMillis'];
        if (remaining is int) {
          result[lineId] = remaining;
        } else if (remaining is num) {
          result[lineId] = remaining.round();
        }
      }
      return result;
    }
    return const {};
  }

  // =====================================================
  // RETURN RECORDS
  // =====================================================

  @override
  Future<List<ReturnRecordModel>> fetchAllReturns() async {
    final salesFuture = _get(
      '/returns/sales',
      query: const {'limit': '100', 'includeItems': 'true'},
    );
    final purchaseFuture = _get(
      '/returns/purchase',
      query: const {'limit': '100', 'includeItems': 'true'},
    );

    final results = await Future.wait<Object?>([salesFuture, purchaseFuture]);
    final rawSales = results[0];
    final rawPurchase = results[1];

    final salesReturns = rawSales == null
        ? <ReturnRecordModel>[]
        : _asList(rawSales, 'sales returns')
              .map(
                (entry) => ReturnRecordModel.fromJson(
                  _asStringMap(entry, 'sales return'),
                ),
              )
              .toList(growable: false);

    final purchaseReturns = rawPurchase == null
        ? <ReturnRecordModel>[]
        : _asList(rawPurchase, 'purchase returns')
              .map(
                (entry) => ReturnRecordModel.fromJson(
                  _asStringMap(entry, 'purchase return'),
                ),
              )
              .toList(growable: false);

    final combined = <ReturnRecordModel>[...salesReturns, ...purchaseReturns];
    combined.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return combined;
  }

  @override
  Future<ReturnRecordModel?> fetchReturnById(
    String returnId, {
    ReturnType? returnType,
  }) async {
    try {
      final data = await _get(
        '/returns/${_segment(returnType)}/${returnId.trim()}',
      );
      if (data == null) return null;
      return ReturnRecordModel.fromJson(_asStringMap(data, 'return record'));
    } on ApiException catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }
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
    final docKey = returnType == ReturnType.purchase
        ? 'purchaseId'
        : 'invoiceId';
    final payload = <String, dynamic>{
      docKey: int.tryParse(sourceDocumentId.trim()) ?? sourceDocumentId,
      'returnDate': _formatDateOnly(returnDate),
      'reason': reason.trim(),
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      if (preferredSettlementMethod != null)
        'preferredSettlementMethod': preferredSettlementMethod.name,
      if (clientRequestId != null && clientRequestId.trim().isNotEmpty)
        'clientRequestId': clientRequestId.trim(),
      'requestedQuantitiesMillisByLineId': requestedQuantitiesMillisByLineId,
    };

    final data = await _post('/returns/${_segment(returnType)}', payload);
    return ReturnRecordModel.fromJson(
      _asStringMap(data, 'created ${returnType.name} return'),
    );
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
    final payload = <String, dynamic>{
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      'items': approvedItems
          .map(
            (item) => {
              'returnItemId':
                  int.tryParse(item.returnItemId) ?? item.returnItemId,
              'approvedQuantityMillis': item.approvedQuantityMillis,
              'resalableQuantityMillis': item.resalableQuantityMillis,
              'damagedQuantityMillis': item.damagedQuantityMillis,
              'isConditionInspected': item.isConditionInspected,
              if (item.inspectionNotes != null)
                'inspectionNotes': item.inspectionNotes,
            },
          )
          .toList(growable: false),
    };

    final data = await _post(
      '/returns/${_segment(returnType)}/${returnId.trim()}/approve',
      payload,
    );
    return ReturnRecordModel.fromJson(
      _asStringMap(data, 'approved return'),
    );
  }

  @override
  Future<ReturnRecordModel> rejectReturn({
    required String returnId,
    required String rejectedBy,
    required String rejectionReason,
    DateTime? rejectedAt,
    ReturnType? returnType,
  }) async {
    final data = await _post(
      '/returns/${_segment(returnType)}/${returnId.trim()}/reject',
      {'rejectionReason': rejectionReason.trim()},
    );
    return ReturnRecordModel.fromJson(
      _asStringMap(data, 'rejected return'),
    );
  }

  @override
  Future<ReturnRecordModel> cancelReturn({
    required String returnId,
    required String cancelledBy,
    String? reason,
    DateTime? cancelledAt,
    ReturnType? returnType,
  }) async {
    final effectiveReason = (reason != null && reason.trim().isNotEmpty)
        ? reason.trim()
        : 'Cancelled by user';
    final data = await _post(
      '/returns/${_segment(returnType)}/${returnId.trim()}/cancel',
      {'cancellationReason': effectiveReason},
    );
    return ReturnRecordModel.fromJson(
      _asStringMap(data, 'cancelled return'),
    );
  }

  @override
  Future<ReturnRecordModel> completeReturn({
    required String returnId,
    String? notes,
    ReturnType? returnType,
  }) async {
    final data = await _post(
      '/returns/${_segment(returnType)}/${returnId.trim()}/complete',
      {if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim()},
    );
    return ReturnRecordModel.fromJson(
      _asStringMap(data, 'completed return'),
    );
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
    final data = await _post('/returns/sales/${returnId.trim()}/receive', {
      if (reference != null && reference.trim().isNotEmpty)
        'reference': reference.trim(),
    });
    return ReturnRecordModel.fromJson(
      _asStringMap(data, 'received sales return'),
    );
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
    final data = await _post(
      '/returns/purchase/${returnId.trim()}/prepare-dispatch',
      {
        if (dispatchCarrier != null && dispatchCarrier.trim().isNotEmpty)
          'dispatchCarrier': dispatchCarrier.trim(),
        if (dispatchReference != null && dispatchReference.trim().isNotEmpty)
          'dispatchReference': dispatchReference.trim(),
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
    );
    return ReturnRecordModel.fromJson(
      _asStringMap(data, 'prepared purchase return'),
    );
  }

  @override
  Future<ReturnRecordModel> markPurchaseReturnDispatched({
    required String returnId,
    required String dispatchedBy,
    String? dispatchCarrier,
    String? dispatchReference,
    DateTime? dispatchedAt,
  }) async {
    final data = await _post(
      '/returns/purchase/${returnId.trim()}/dispatch',
      {
        if (dispatchCarrier != null && dispatchCarrier.trim().isNotEmpty)
          'dispatchCarrier': dispatchCarrier.trim(),
        if (dispatchReference != null && dispatchReference.trim().isNotEmpty)
          'dispatchReference': dispatchReference.trim(),
      },
    );
    return ReturnRecordModel.fromJson(
      _asStringMap(data, 'dispatched purchase return'),
    );
  }

  @override
  Future<Map<String, Map<StockCondition, int>>> fetchBranchStockBalancesMillis(
    String branchId,
  ) async {
    final data = await _get('/returns/branch-stock/${branchId.trim()}');
    if (data == null) return const {};
    final map = _asStringMap(data, 'branch stock balances');
    final result = <String, Map<StockCondition, int>>{};
    for (final entry in map.entries) {
      final condMap = _asStringMap(entry.value, 'product stock balance');
      final resalable = condMap['resalable'];
      final damaged = condMap['damaged'];
      result[entry.key] = {
        StockCondition.resalable: resalable is num ? resalable.round() : 0,
        StockCondition.damaged: damaged is num ? damaged.round() : 0,
      };
    }
    return result;
  }

  @override
  Future<List<StockAdjustmentModel>> fetchStockAdjustmentsForReturn(
    String returnId, {
    ReturnType? returnType,
  }) async {
    final data = await _get(
      '/returns/${_segment(returnType)}/${returnId.trim()}/stock-adjustments',
    );
    if (data == null) return const [];
    return _asList(data, 'stock adjustments')
        .map(
          (entry) => StockAdjustmentModel.fromJson(
            _asStringMap(entry, 'stock adjustment'),
          ),
        )
        .toList(growable: false);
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
    final payload = <String, dynamic>{
      'method': method.name,
      'amountPaise': amountPaise,
      if (referenceNumber != null && referenceNumber.trim().isNotEmpty)
        'referenceNumber': referenceNumber.trim(),
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      if (clientRequestId != null && clientRequestId.trim().isNotEmpty)
        'clientRequestId': clientRequestId.trim(),
    };

    final data = await _post(
      '/returns/${_segment(returnType)}/${returnId.trim()}/settle',
      payload,
    );
    final map = _asStringMap(data, 'settlement response');
    return SettlementRecordModel.fromJson(
      _asStringMap(map['settlement'], 'settlement record'),
    );
  }

  @override
  Future<List<SettlementRecordModel>> fetchSettlementsForReturn(
    String returnId, {
    ReturnType? returnType,
  }) async {
    final data = await _get(
      '/returns/${_segment(returnType)}/${returnId.trim()}',
    );
    if (data == null) return const [];
    final map = _asStringMap(data, 'return record');
    final rawSettlements = map['settlements'];
    if (rawSettlements == null) return const [];
    return _asList(rawSettlements, 'settlements')
        .map(
          (entry) => SettlementRecordModel.fromJson(
            _asStringMap(entry, 'settlement'),
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<int> fetchOutstandingSettlementPaise(
    String returnId, {
    ReturnType? returnType,
  }) async {
    final data = await _get(
      '/returns/${_segment(returnType)}/${returnId.trim()}',
    );
    if (data == null) return 0;
    final map = _asStringMap(data, 'return record');
    final paise = map['outstandingAmountPaise'];
    if (paise is int) return paise;
    if (paise is num) return paise.round();
    final rupees = map['outstandingAmount'];
    if (rupees is num) return rupeesToPaise(rupees);
    return 0;
  }
}
