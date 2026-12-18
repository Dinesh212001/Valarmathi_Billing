import '../../core/network/api_client.dart';

class PurchasesApiService {
  PurchasesApiService._();

  static final PurchasesApiService instance = PurchasesApiService._();

  final ApiClient _api = ApiClient.instance;

  // GET: Load all purchases
  Future<List<Map<String, dynamic>>> getPurchases() async {
    final result = await _api.get('/purchases');

    if (result is! List) {
      return [];
    }

    return result
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  // GET: Load one purchase
  Future<Map<String, dynamic>> getPurchase(String databaseId) async {
    final result = await _api.get('/purchases/$databaseId');

    if (result is! Map) {
      throw const ApiException(500, 'Invalid purchase response.');
    }

    return Map<String, dynamic>.from(result);
  }

  // POST: Create purchase
  Future<Map<String, dynamic>> createPurchase(Map<String, dynamic> data) async {
    final result = await _api.post('/purchases', data);

    if (result is! Map) {
      throw const ApiException(500, 'Invalid purchase response.');
    }

    return Map<String, dynamic>.from(result);
  }

  // POST: Record purchase item payments
  Future<Map<String, dynamic>> recordPurchasePayments(
    String databaseId,
    List<Map<String, dynamic>> payments,
  ) async {
    final result = await _api.post('/purchases/$databaseId/payments', {
      'payments': payments,
    });

    if (result is! Map) {
      throw const ApiException(500, 'Invalid payment response.');
    }

    return Map<String, dynamic>.from(result);
  }

  // PUT: Update purchase
  Future<Map<String, dynamic>> updatePurchase(
    String databaseId,
    Map<String, dynamic> data,
  ) async {
    final result = await _api.put('/purchases/$databaseId', data);

    if (result is! Map) {
      throw const ApiException(500, 'Invalid purchase response.');
    }

    return Map<String, dynamic>.from(result);
  }

  // DELETE: Remove purchase
  Future<void> deletePurchase(String databaseId) async {
    await _api.delete('/purchases/$databaseId');
  }

  // GET: Load purchase return history
  Future<List<Map<String, dynamic>>> getPurchaseReturns() async {
    final result = await _api.get('/purchases/returns');

    if (result is! List) {
      return [];
    }

    return result
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  // POST: Create purchase return
  Future<Map<String, dynamic>> createPurchaseReturn(
    Map<String, dynamic> data,
  ) async {
    final result = await _api.post('/purchases/returns', data);

    if (result is! Map) {
      throw const ApiException(500, 'Invalid purchase return response.');
    }

    return Map<String, dynamic>.from(result);
  }

  // PUT: Approve / Mark purchase return as returned
  Future<Map<String, dynamic>> updatePurchaseReturnStatus(
    String databaseId,
    String status,
  ) async {
    final result = await _api.put('/purchases/returns/$databaseId/status', {
      'status': status,
    });

    if (result is! Map) {
      throw const ApiException(500, 'Invalid return status response.');
    }

    return Map<String, dynamic>.from(result);
  }
}
