import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class SharedFurnitureProduct {
  final String code;
  final String name;
  final String category;
  final String material;
  final String dimensions;

  // Separate dimensions used by the Products screen.
  final double? length;
  final double? width;
  final double? depth;
  final double? height;
  final String dimensionUnit;

  // Existing price field continues as Selling Price.
  final double price;

  // Manufacturing cost.
  final double productionCost;

  final int stock;
  final int minimumStock;

  const SharedFurnitureProduct({
    required this.code,
    required this.name,
    required this.category,
    required this.material,
    required this.dimensions,
    this.length,
    this.width,
    this.depth,
    this.height,
    this.dimensionUnit = 'cm',
    required this.price,
    this.productionCost = 0,
    required this.stock,
    required this.minimumStock,
  });

  factory SharedFurnitureProduct.fromJson(Map<String, dynamic> json) {
    double? readNullableDouble(dynamic value) {
      if (value == null) return null;
      if (value is num) return value.toDouble();
      return double.tryParse(value.toString());
    }

    return SharedFurnitureProduct(
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      category: json['category']?.toString() ?? 'Others',
      material: json['material']?.toString() ?? '',
      dimensions: json['dimensions']?.toString() ?? '',
      length: readNullableDouble(json['length']),
      width: readNullableDouble(json['width']),
      depth: readNullableDouble(json['depth']),
      height: readNullableDouble(json['height']),
      dimensionUnit: json['dimensionUnit']?.toString() ?? 'cm',
      price: (json['price'] as num?)?.toDouble() ??
          double.tryParse(json['price']?.toString() ?? '') ??
          0,
      productionCost: (json['productionCost'] as num?)?.toDouble() ??
          double.tryParse(json['productionCost']?.toString() ?? '') ??
          0,
      stock: (json['stock'] as num?)?.toInt() ??
          int.tryParse(json['stock']?.toString() ?? '') ??
          0,
      minimumStock: (json['minimumStock'] as num?)?.toInt() ??
          int.tryParse(json['minimumStock']?.toString() ?? '') ??
          0,
    );
  }

  Map<String, dynamic> toJson() => {
        'code': code,
        'name': name,
        'category': category,
        'material': material,
        'dimensions': dimensions,
        'length': length,
        'width': width,
        'depth': depth,
        'height': height,
        'dimensionUnit': dimensionUnit,
        'price': price,
        'productionCost': productionCost,
        'stock': stock,
        'minimumStock': minimumStock,
      };
}

class ProductInventoryStore {
  static const String storageKey = 'valarmathi_shared_products_v1';

  static Future<List<SharedFurnitureProduct>> loadProducts() async {
    final prefs = await SharedPreferences.getInstance();
    final savedData = prefs.getString(storageKey);

    if (savedData == null || savedData.isEmpty) return [];

    final decoded = jsonDecode(savedData);
    if (decoded is! List) return [];

    return decoded
        .whereType<Map>()
        .map(
          (item) => SharedFurnitureProduct.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();
  }

  static Future<void> saveProducts(
    List<SharedFurnitureProduct> products,
  ) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(
      storageKey,
      jsonEncode(products.map((product) => product.toJson()).toList()),
    );
  }
}
