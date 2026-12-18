import '../../core/network/api_client.dart';

class InventoryApiService {
  InventoryApiService._();

  static final InventoryApiService instance = InventoryApiService._();

  Future<List<Map<String, dynamic>>> fetchInventory({
    String? search,
  }) async {
    final query = <String, String>{};

    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }

    final data = await ApiClient.instance.get(
      '/inventory',
      query: query.isEmpty ? null : query,
    );

    return (data as List)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<List<Map<String, dynamic>>> fetchMovements({
    String? search,
  }) async {
    final query = <String, String>{};

    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }

    final data = await ApiClient.instance.get(
      '/inventory/movements',
      query: query.isEmpty ? null : query,
    );

    return (data as List)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<Map<String, dynamic>> createMovement(
    Map<String, dynamic> movement, {
    bool withoutBusinessAccountScope = false,
  }) async {
    final data = withoutBusinessAccountScope
        ? await ApiClient.instance.postWithoutBusinessAccountScope(
            '/inventory/movements',
            movement,
          )
        : await ApiClient.instance.post('/inventory/movements', movement);

    return Map<String, dynamic>.from(data as Map);
  }

  Future<Map<String, dynamic>> transferStock(
    Map<String, dynamic> transfer,
  ) async {
    final data = await ApiClient.instance.post(
      '/inventory/transfers',
      transfer,
    );

    return Map<String, dynamic>.from(data as Map);
  }
}
