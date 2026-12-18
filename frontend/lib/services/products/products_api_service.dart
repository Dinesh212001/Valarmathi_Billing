import '../../core/network/api_client.dart';
import '../api_helpers.dart';

class ProductCategory {
  final int id;
  final String name;

  const ProductCategory({
    required this.id,
    required this.name,
  });

  factory ProductCategory.fromJson(Map<String, dynamic> json) {
    return ProductCategory(
      id: apiInt(json['id']),
      name: apiStr(json['name']),
    );
  }
}

class ProductsApiService {
  ProductsApiService._();

  static final ProductsApiService instance = ProductsApiService._();

  Future<List<ProductCategory>> fetchCategories() async {
    final data = await ApiClient.instance.get('/products/categories');

    return (data as List)
        .map(
          (item) => ProductCategory.fromJson(
            Map<String, dynamic>.from(item as Map),
          ),
        )
        .toList();
  }

  Future<List<Map<String, dynamic>>> fetchProducts({
    String? search,
  }) async {
    final query = <String, String>{};

    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }

    final data = await ApiClient.instance.get(
      '/products',
      query: query.isEmpty ? null : query,
    );

    return (data as List)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<Map<String, dynamic>> createProduct(
    Map<String, dynamic> product,
  ) async {
    final data = await ApiClient.instance.post('/products', product);
    return Map<String, dynamic>.from(data as Map);
  }

  Future<Map<String, dynamic>> updateProduct(
    int id,
    Map<String, dynamic> product,
  ) async {
    final data = await ApiClient.instance.put('/products/$id', product);
    return Map<String, dynamic>.from(data as Map);
  }

  Future<void> deleteProduct(int id) async {
    await ApiClient.instance.delete('/products/$id');
  }
}
