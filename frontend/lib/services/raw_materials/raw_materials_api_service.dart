import '../../core/network/api_client.dart';

class RawMaterialsApiService {
  RawMaterialsApiService._();

  static final RawMaterialsApiService instance = RawMaterialsApiService._();

  Future<List<Map<String, dynamic>>> fetchMaterials({String? search}) async {
    final query = <String, String>{};

    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }

    final data = await ApiClient.instance.get(
      '/raw-materials',
      query: query.isEmpty ? null : query,
    );

    return (data as List)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<Map<String, dynamic>> createMaterial(
    Map<String, dynamic> material,
  ) async {
    final data = await ApiClient.instance.post('/raw-materials', material);
    return Map<String, dynamic>.from(data as Map);
  }

  Future<Map<String, dynamic>> updateMaterial(
    int id,
    Map<String, dynamic> material,
  ) async {
    final data = await ApiClient.instance.put('/raw-materials/$id', material);
    return Map<String, dynamic>.from(data as Map);
  }

  Future<void> deleteMaterial(int id) async {
    await ApiClient.instance.delete('/raw-materials/$id');
  }

  Future<Map<String, dynamic>> addPurchase(
    int materialId,
    Map<String, dynamic> purchase,
  ) async {
    final data = await ApiClient.instance.post(
      '/raw-materials/$materialId/purchases',
      purchase,
    );
    return Map<String, dynamic>.from(data as Map);
  }

  Future<Map<String, dynamic>> addUsage(
    int materialId,
    Map<String, dynamic> usage,
  ) async {
    final data = await ApiClient.instance.post(
      '/raw-materials/$materialId/usages',
      usage,
    );
    return Map<String, dynamic>.from(data as Map);
  }
}
