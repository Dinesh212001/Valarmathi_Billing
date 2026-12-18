import '../network/api_client.dart';

/// Customer and dealer API, including server-side report filtering.
class CustomerApiService {
  CustomerApiService._();
  static final CustomerApiService instance = CustomerApiService._();

  Future<List<Map<String, dynamic>>> list({
    String? search,
    String period = 'all',
    int? year,
    int? month,
    DateTime? date,
    String? status,
    String? type,
  }) async {
    final normalizedPeriod = period.trim().toLowerCase();
    const allowed = {'all', 'weekly', 'monthly', 'yearly'};
    if (!allowed.contains(normalizedPeriod)) {
      throw ArgumentError.value(period, 'period', 'Use all, weekly, monthly or yearly.');
    }
    if (normalizedPeriod == 'yearly' &&
        (year == null || year < 2000 || year > 2050)) {
      throw ArgumentError('Yearly reports require a year from 2000 to 2050.');
    }
    if (normalizedPeriod == 'monthly' &&
        (year == null || year < 2000 || year > 2050 ||
         month == null || month < 1 || month > 12)) {
      throw ArgumentError('Monthly reports require a valid month and year.');
    }

    final query = <String, String>{'period': normalizedPeriod};
    final trimmed = search?.trim();
    if (trimmed != null && trimmed.isNotEmpty) query['search'] = trimmed;
    if (year != null) query['year'] = '$year';
    if (month != null) query['month'] = '$month';
    if (date != null) {
      query['date'] = '${date.year.toString().padLeft(4, '0')}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}';
    }
    if (status != null && status.isNotEmpty) query['status'] = status.toLowerCase();
    if (type != null && type.isNotEmpty) query['type'] = type.toLowerCase();

    final data = await ApiClient.instance.get('/customers', query: query);
    if (data == null) return <Map<String, dynamic>>[];
    if (data is! List) {
      throw const FormatException(
        'Invalid GET /api/customers response: expected a list in data.',
      );
    }
    return data.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  Future<int> create(Map<String, dynamic> customer) async {
    final data = await ApiClient.instance.post('/customers', customer);
    if (data is Map && data['id'] != null) return int.parse(data['id'].toString());
    return 0;
  }

  Future<void> update(String id, Map<String, dynamic> customer) async {
    await ApiClient.instance.put('/customers/$id', customer);
  }

  Future<void> delete(String id) async {
    await ApiClient.instance.delete('/customers/$id');
  }

  /// Sends a WhatsApp payment reminder through the secured backend.
  /// The backend calculates the live invoice balance and calls Meta Cloud API.
  Future<Map<String, dynamic>> sendPaymentReminder(String customerId) async {
    final data = await ApiClient.instance.post(
      '/customers/$customerId/payment-reminder',
      <String, dynamic>{
        'businessAccountId': ApiClient.instance.businessAccountId,
      },
    );
    if (data is! Map) {
      throw const FormatException('Invalid WhatsApp reminder response.');
    }
    return Map<String, dynamic>.from(data);
  }

  Future<void> setActive(String id, bool isActive) async {
    await ApiClient.instance.patch('/customers/$id/status', {'isActive': isActive});
  }
}
