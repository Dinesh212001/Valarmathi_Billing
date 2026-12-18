import '../../core/network/api_client.dart';

class PaymentsApiService {
  PaymentsApiService._();

  static final PaymentsApiService instance = PaymentsApiService._();

  final ApiClient _api = ApiClient.instance;
  String _mapPaymentMethod(String method) {
    switch (method.toLowerCase()) {
      case 'cash':
        return 'cash';
      case 'upi':
        return 'upi';
      case 'card':
        return 'card';
      case 'bank transfer':
        return 'bank_transfer';
      case 'cheque':
        return 'cheque';
      default:
        return method.toLowerCase();
    }
  }

  String _mapPaymentStatus(String status) {
    switch (status.toLowerCase().trim()) {
      case 'paid':
      case 'fully paid':
      case 'partially paid':
      case 'success':
        return 'success';

      case 'pending':
        return 'pending';

      case 'failed':
        return 'failed';

      case 'refunded':
        return 'refunded';

      default:
        return 'pending';
    }
  }

  Future<List<Map<String, dynamic>>> getPayments({
    required int? businessAccountId,
    String search = '',
  }) async {
    final previousAccountId = _api.businessAccountId;
    _api.businessAccountId = businessAccountId;

    try {
      _api.businessAccountId = businessAccountId;

      final result = await _api.get(
        '/payments',
        query: {if (search.trim().isNotEmpty) 'search': search.trim()},
      );

      if (result is! List) {
        throw const ApiException(500, 'Invalid payment response from server.');
      }

      return result
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } finally {
      _api.businessAccountId = previousAccountId;
    }
  }

  Future<Map<String, dynamic>> getPaymentById({
    required int paymentId,
    required int? businessAccountId,
  }) async {
    final previousAccountId = _api.businessAccountId;

    try {
      _api.businessAccountId = businessAccountId;

      final result = await _api.get('/payments/$paymentId');

      if (result is! Map) {
        throw const ApiException(
          500,
          'Invalid payment details response from server.',
        );
      }

      return Map<String, dynamic>.from(result);
    } finally {
      _api.businessAccountId = previousAccountId;
    }
  }

  

  Future<List<Map<String, dynamic>>> getInvoices({
    int? businessAccountId,
    int? partyId,
    String search = '',
  }) async {
    final previousAccountId = _api.businessAccountId;

    try {
      // Null means: fetch invoices from all authorized business accounts.
      _api.businessAccountId = null;

      final result = await _api.get(
        '/payments/invoices',
        query: {
          if (partyId != null) 'partyId': partyId.toString(),
          if (search.trim().isNotEmpty) 'search': search.trim(),
        },
      );

      if (result is! List) {
        throw const ApiException(500, 'Invalid invoice response from server.');
      }

      return result
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } finally {
      _api.businessAccountId = previousAccountId;
    }
  }

  // Dashboard - Fetch all issued invoices
  Future<List<Map<String, dynamic>>> getDashboardInvoices({
    required int? businessAccountId,
    String search = '',
  }) async {
    final previousAccountId = _api.businessAccountId;

    try {
      _api.businessAccountId = businessAccountId;

      final result = await _api.get(
        '/payments/dashboard-invoices',
        query: {if (search.trim().isNotEmpty) 'search': search.trim()},
      );

      if (result is! List) {
        throw const ApiException(
          500,
          'Invalid dashboard invoice response from server.',
        );
      }

      return result
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } finally {
      _api.businessAccountId = previousAccountId;
    }
  }

  Future<void> deletePayment({
    required int paymentId,
    required int businessAccountId,
  }) async {
    final previousAccountId = _api.businessAccountId;

    try {
      _api.businessAccountId = businessAccountId;

      await _api.delete('/payments/$paymentId');
    } finally {
      _api.businessAccountId = previousAccountId;
    }
  }

  Future<Map<String, dynamic>> createPayment({
    required int businessAccountId,
    required int partyId,
    required int invoiceId,
    required DateTime paymentDate,
    required double amount,
    required String method,
    String referenceNo = '',
    String notes = '',
    String status = 'Paid',
  }) async {
    final previousAccountId = _api.businessAccountId;

    try {
      _api.businessAccountId = businessAccountId;

      final result = await _api.post('/payments', {
        'partyId': partyId,
        'invoiceId': invoiceId,
        'paymentDate':
            '${paymentDate.year}-'
            '${paymentDate.month.toString().padLeft(2, '0')}-'
            '${paymentDate.day.toString().padLeft(2, '0')}',
        'amount': amount,
        'method': _mapPaymentMethod(method),
        'status': _mapPaymentStatus(status),
        'isAdvance': false,
        'referenceNo': referenceNo,
        'notes': notes,
      });

      if (result is! Map) {
        throw const ApiException(500, 'Invalid payment response from server.');
      }

      return Map<String, dynamic>.from(result);
    } finally {
      _api.businessAccountId = previousAccountId;
    }
  }

  Future<Map<String, dynamic>> updatePayment({
    required int paymentId,
    required int businessAccountId,
    required int partyId,
    required int invoiceId,
    required DateTime paymentDate,
    required double amount,
    required String method,
    String referenceNo = '',
    String notes = '',
    String status = 'Paid',
  }) async {
    final previousAccountId = _api.businessAccountId;

    try {
      _api.businessAccountId = businessAccountId;

      final result = await _api.put('/payments/$paymentId', {
        'partyId': partyId,
        'invoiceId': invoiceId,
        'paymentDate':
            '${paymentDate.year}-'
            '${paymentDate.month.toString().padLeft(2, '0')}-'
            '${paymentDate.day.toString().padLeft(2, '0')}',
        'amount': amount,
        'method': _mapPaymentMethod(method),
        'status': _mapPaymentStatus(status),
        'isAdvance': false,
        'referenceNo': referenceNo,
        'notes': notes,
      });

      if (result is! Map) {
        throw const ApiException(500, 'Invalid payment response from server.');
      }

      return Map<String, dynamic>.from(result);
    } finally {
      _api.businessAccountId = previousAccountId;
    }
  }
}
