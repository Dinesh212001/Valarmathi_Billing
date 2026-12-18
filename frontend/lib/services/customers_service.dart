import '../core/network/api_client.dart';

/// API service for the Customers & Dealers module.
///
/// Matches the backend routes:
/// GET    /api/customers
/// POST   /api/customers
/// PUT    /api/customers/:id
/// PATCH  /api/customers/:id/status
/// DELETE /api/customers/:id
///
/// ApiClient unwraps the backend { success, data } response.
class CustomerApiService {
  CustomerApiService._();

  static final CustomerApiService instance = CustomerApiService._();

  static const Set<String> _allowedPeriods = {
    'all',
    'weekly',
    'monthly',
    'yearly',
  };

  /// Fetch customers and dealers with optional search and report filters.
  /// Weekly requires [date]; monthly requires [year] and [month];
  /// yearly requires [year].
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

    if (!_allowedPeriods.contains(normalizedPeriod)) {
      throw ArgumentError.value(
        period,
        'period',
        'Period must be all, weekly, monthly or yearly.',
      );
    }

    if (normalizedPeriod == 'weekly' && date == null) {
      throw ArgumentError('Weekly reports require a selected date.');
    }
    
    if (normalizedPeriod == 'monthly') {
      if (year == null || year < 2000 || year > 2050) {
        throw ArgumentError('Monthly reports require a year from 2000 to 2050.');
      }
      if (month == null || month < 1 || month > 12) {
        throw ArgumentError('Monthly reports require a valid month from 1 to 12.');
      }
    }

    if (normalizedPeriod == 'yearly' &&
        (year == null || year < 2000 || year > 2050)) {
      throw ArgumentError('Yearly reports require a year from 2000 to 2050.');
    }

    final query = <String, String>{'period': normalizedPeriod};

    final searchText = search?.trim();
    if (searchText != null && searchText.isNotEmpty) {
      query['search'] = searchText;
    }

    if (year != null) query['year'] = year.toString();
    if (month != null) query['month'] = month.toString();
    if (date != null) query['date'] = _formatDate(date);

    final normalizedStatus = status?.trim().toLowerCase();
    if (normalizedStatus != null &&
        normalizedStatus.isNotEmpty &&
        normalizedStatus != 'all') {
      if (!{'active', 'inactive'}.contains(normalizedStatus)) {
        throw ArgumentError('Status must be active or inactive.');
      }
      query['status'] = normalizedStatus;
    }

    final normalizedType = type?.trim().toLowerCase();
    if (normalizedType != null &&
        normalizedType.isNotEmpty &&
        normalizedType != 'all') {
      if (!{'customer', 'dealer'}.contains(normalizedType)) {
        throw ArgumentError('Type must be customer or dealer.');
      }
      query['type'] = normalizedType;
    }

    final response = await ApiClient.instance.get(
      '/customers',
      query: query,
    );

    if (response == null) return <Map<String, dynamic>>[];

    if (response is! List) {
      throw const FormatException(
        'Invalid GET /api/customers response. Expected a list in data.',
      );
    }

    return response.map((item) {
      if (item is! Map) {
        throw const FormatException(
          'Invalid customer record returned by the server.',
        );
      }
      return Map<String, dynamic>.from(item);
    }).toList();
  }

  /// Create a customer or dealer.
  Future<int> create(Map<String, dynamic> customer) async {
    _validatePartyPayload(customer, includeOpeningBalance: true);

    final response = await ApiClient.instance.post('/customers', customer);
    return _readId(response, 'create customer');
  }

  /// Update an existing customer or dealer.
  /// Do not send openingBalance during an edit.
  Future<void> update(
    String id,
    Map<String, dynamic> customer,
  ) async {
    final normalizedId = _validateId(id);
    _validatePartyPayload(customer, includeOpeningBalance: false);

    await ApiClient.instance.put('/customers/$normalizedId', customer);
  }

  /// Activate or deactivate a customer/dealer.
  Future<void> setActive(String id, bool isActive) async {
    final normalizedId = _validateId(id);

    await ApiClient.instance.patch(
      '/customers/$normalizedId/status',
      {'isActive': isActive},
    );
  }

  /// Permanently delete a customer/dealer.
  /// Backend HTTP 409 means linked transactions prevent deletion.
  Future<void> delete(String id) async {
    final normalizedId = _validateId(id);
    await ApiClient.instance.delete('/customers/$normalizedId');
  }

  static String _formatDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  static String _validateId(String id) {
    final value = int.tryParse(id.trim());
    if (value == null || value <= 0) {
      throw ArgumentError.value(
        id,
        'id',
        'Customer ID must be a positive integer.',
      );
    }
    return value.toString();
  }

  static int _readId(dynamic response, String operation) {
    if (response is Map && response['id'] != null) {
      final id = int.tryParse(response['id'].toString());
      if (id != null && id > 0) return id;
    }

    throw FormatException(
      'The server did not return a valid customer ID after $operation.',
    );
  }

  static void _validatePartyPayload(
    Map<String, dynamic> customer, {
    required bool includeOpeningBalance,
  }) {
    final type =
        (customer['type'] ?? 'customer').toString().trim().toLowerCase();

    if (type != 'customer' && type != 'dealer') {
      throw ArgumentError('Type must be customer or dealer.');
    }

    if ((customer['name'] ?? '').toString().trim().isEmpty) {
      throw ArgumentError('Customer / dealer name is required.');
    }

    final email = (customer['email'] ?? '').toString().trim();
    if (email.isNotEmpty &&
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      throw ArgumentError('Enter a valid email address.');
    }

    final creditLimit = customer['creditLimit'];
    if (creditLimit != null && creditLimit.toString().trim().isNotEmpty) {
      final amount = double.tryParse(creditLimit.toString());
      if (amount == null || !amount.isFinite || amount < 0) {
        throw ArgumentError(
          'Credit limit must be a valid non-negative amount.',
        );
      }
    }

    if (includeOpeningBalance) {
      final openingBalance = customer['openingBalance'] ?? 0;
      final amount = double.tryParse(openingBalance.toString());
      if (amount == null || !amount.isFinite || amount < 0) {
        throw ArgumentError(
          'Opening balance must be a valid non-negative amount.',
        );
      }
    }
  }
}
