import 'package:flutter/material.dart';

import '../../core/config/app_config.dart';
import '../../core/network/api_client.dart';
import '../../core/services/product_inventory_store.dart';
import '../../core/theme/app_colors.dart';
import '../../services/api_helpers.dart';
import '../../services/products/products_api_service.dart';
import '../../models/auth/app_user.dart';
import '../../core/services/inventory_status.dart';

class FurnitureProduct {
  int? id;
  int? categoryId;
  List<int> businessAccountIds;

  String code;
  String name;
  String category;
  String material;

  // Old dimensions text is retained for existing products.
  String dimensions;

  // New separate dimension fields.
  double? length;
  double? width;
  double? depth;
  double? height;
  String dimensionUnit;

  String hsnCode;
  String unit;

  double price;
  double productionCost;
  double gstRate;

  int stock;
  int minimumStock;

  FurnitureProduct({
    this.id,
    this.categoryId,
    this.businessAccountIds = const [],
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
    this.hsnCode = '',
    this.unit = 'Nos',
    required this.price,
    this.productionCost = 0,
    this.gstRate = 18,
    required this.stock,
    required this.minimumStock,
  });

  /// Builds a [FurnitureProduct] from a backend API JSON map safely handling
  /// stringified numbers and heterogeneous `businessAccountIds` elements.
  factory FurnitureProduct.fromJson(Map<String, dynamic> json) {
    return FurnitureProduct(
      id: apiNullableInt(json['id']),
      categoryId: apiNullableInt(json['categoryId']),
      businessAccountIds: apiIntList(json['businessAccountIds']),
      code: apiStr(json['code']),
      name: apiStr(json['name']),
      category: json['category']?.toString() ?? 'Other',
      material: apiStr(json['material']),
      dimensions: apiStr(json['dimensions']),
      length: apiNullableDouble(json['length']),
      width: apiNullableDouble(json['width']),
      depth: apiNullableDouble(json['depth']),
      height: apiNullableDouble(json['height']),
      dimensionUnit: json['dimensionUnit']?.toString() ?? 'cm',
      hsnCode: apiStr(json['hsnCode']),
      unit: json['unit']?.toString() ?? 'Nos',
      price: apiDouble(json['sellingPrice'] ?? json['price']),
      productionCost: apiDouble(json['productionCost']),
      gstRate: apiDouble(json['gstRate'], 18),
      stock: apiInt(json['stock']),
      minimumStock: apiInt(json['minStockLevel'] ?? json['minimumStock']),
    );
  }

  String get dimensionsInInches {
    // Length / Width / Depth / Height - show only what was entered, with its letter.
    if (length != null || width != null || depth != null || height != null) {
      final unit = dimensionUnit.toLowerCase();
      double conv(double v) {
        if (unit == 'cm') return v / 2.54;
        if (unit == 'feet') return v * 12;
        return v;
      }

      String fmt(double v) =>
          v.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
      final parts = <String>[
        if (length != null) 'L ${fmt(conv(length!))}',
        if (width != null) 'W ${fmt(conv(width!))}',
        if (depth != null) 'D ${fmt(conv(depth!))}',
        if (height != null) 'H ${fmt(conv(height!))}',
      ];
      return '${parts.join(' x ')} inches';
    }

    double? l = length;
    double? w = width;
    double? h = height;
    String sourceUnit = dimensionUnit.toLowerCase();

    // Read old dimensions text if separate values are unavailable.
    if (l == null || w == null || h == null) {
      final values = RegExp(r'\d+(?:\.\d+)?')
          .allMatches(dimensions)
          .map((match) => double.parse(match.group(0)!))
          .toList();

      if (values.length != 3) return dimensions;

      l = values[0];
      w = values[1];
      h = values[2];

      if (RegExp(r'\bft\b', caseSensitive: false).hasMatch(dimensions)) {
        sourceUnit = 'feet';
      } else if (RegExp(
        r'\bin(?:ches)?\b',
        caseSensitive: false,
      ).hasMatch(dimensions)) {
        sourceUnit = 'inches';
      } else {
        sourceUnit = 'cm';
      }
    }

    double convert(double value) {
      if (sourceUnit == 'cm') return value / 2.54;
      if (sourceUnit == 'feet') return value * 12;
      return value;
    }

    String format(double value) {
      return value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
    }

    return '${format(convert(l))} x '
        '${format(convert(w))} x '
        '${format(convert(h))} inches';
  }
}

class ProductsScreen extends StatefulWidget {
  final List<BusinessAccount> businessAccounts;

  const ProductsScreen({super.key, this.businessAccounts = const []});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  String selectedCategory = 'All Products';
  String searchQuery = '';
  String selectedInventoryType = 'finished_furniture';

  bool isLoading = true;

  List<String> categories = [
    'All Products',
    'Sofa',
    'Chair',
    'Table',
    'Bed',
    'Wardrobe',
    'Office Furniture',
    'Others',
  ];

  Map<String, int> categoryIds = {};

  final List<FurnitureProduct> products = [
    FurnitureProduct(
      code: 'VI-SOF-001',
      name: 'Premium 3 Seater Sofa',
      category: 'Sofa',
      material: 'Teak Wood',
      dimensions: '210 x 90 x 85 cm',
      price: 45001,
      stock: 12,
      minimumStock: 5,
    ),
    FurnitureProduct(
      code: 'VI-CHR-001',
      name: 'Classic Wooden Chair',
      category: 'Chair',
      material: 'Solid Wood',
      dimensions: '45 x 50 x 95 cm',
      price: 8500,
      stock: 25,
      minimumStock: 10,
    ),
    FurnitureProduct(
      code: 'VI-TBL-001',
      name: 'Dining Table - 6 Seater',
      category: 'Table',
      material: 'Teak Wood',
      dimensions: '180 x 90 x 75 cm',
      price: 32000,
      stock: 8,
      minimumStock: 4,
    ),
    FurnitureProduct(
      code: 'VI-BED-001',
      name: 'King Size Wooden Bed',
      category: 'Bed',
      material: 'Engineered Wood',
      dimensions: '200 x 180 x 110 cm',
      price: 55001,
      stock: 4,
      minimumStock: 5,
    ),
    FurnitureProduct(
      code: 'VI-WRD-001',
      name: '4 Door Wardrobe',
      category: 'Wardrobe',
      material: 'MDF',
      dimensions: '180 x 60 x 210 cm',
      price: 38000,
      stock: 7,
      minimumStock: 3,
    ),
    FurnitureProduct(
      code: 'VI-OFC-001',
      name: 'Executive Office Chair',
      category: 'Office Furniture',
      material: 'Metal & Leather',
      dimensions: '65 x 65 x 120 cm',
      price: 12500,
      stock: 2,
      minimumStock: 5,
    ),
    FurnitureProduct(
      code: 'VI-TBL-002',
      name: 'Coffee Table',
      category: 'Table',
      material: 'Sheesham Wood',
      dimensions: '100 x 55 x 45 cm',
      price: 15001,
      stock: 18,
      minimumStock: 5,
    ),
    FurnitureProduct(
      code: 'VI-SOF-002',
      name: 'L Shape Corner Sofa',
      category: 'Sofa',
      material: 'Wood & Fabric',
      dimensions: '280 x 180 x 85 cm',
      price: 72000,
      stock: 3,
      minimumStock: 2,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  // LOAD PRODUCTS FROM SHARED STORAGE

  Future<void> _loadProducts() async {
    try {
      if (AppConfig.useBackend) {
        final categoryData = await ProductsApiService.instance
            .fetchCategories();

        final productData = await ProductsApiService.instance.fetchProducts();

        if (!mounted) return;

        setState(() {
          categoryIds = {for (final c in categoryData) c.name: c.id};

          categories = ['All Products', ...categoryData.map((c) => c.name)];

          products
            ..clear()
            ..addAll(
              productData
                  .where((p) => p['isActive'] != false)
                  .map(FurnitureProduct.fromJson),
            );
        });
      } else {
        final saved = await ProductInventoryStore.loadProducts();

        if (!mounted) return;

        if (saved.isNotEmpty) {
          setState(() {
            products
              ..clear()
              ..addAll(
                saved.map(
                  (p) => FurnitureProduct(
                    code: p.code,
                    name: p.name,
                    category: p.category,
                    material: p.material,
                    dimensions: p.dimensions,
                    length: p.length,
                    width: p.width,
                    depth: p.depth,
                    height: p.height,
                    dimensionUnit: p.dimensionUnit,
                    price: p.price,
                    productionCost: p.productionCost,
                    stock: p.stock,
                    minimumStock: p.minimumStock,
                  ),
                ),
              );
          });
        } else {
          await _saveProducts();
        }
      }
    } catch (e) {
      debugPrint('Product load error: $e');

      if (mounted && AppConfig.useBackend) {
        setState(() {
          products.clear();
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  // SAVE PRODUCTS TO SHARED STORAGE

  Future<void> _saveProducts() async {
    try {
      final sharedProducts = products
          .map(
            (p) => SharedFurnitureProduct(
              code: p.code,
              name: p.name,
              category: p.category,
              material: p.material,
              dimensions: p.dimensions,
              length: p.length,
              width: p.width,
              depth: p.depth,
              height: p.height,
              dimensionUnit: p.dimensionUnit,
              price: p.price,
              productionCost: p.productionCost,
              stock: p.stock,
              minimumStock: p.minimumStock,
            ),
          )
          .toList();

      await ProductInventoryStore.saveProducts(sharedProducts);
    } catch (e) {
      debugPrint('Product save error: $e');
      rethrow;
    }
  }

  // FILTER PRODUCTS

  List<FurnitureProduct> get filteredProducts {
    return products.where((product) {
      final categoryMatch =
          selectedCategory == 'All Products' ||
          product.category == selectedCategory;

      final query = searchQuery.toLowerCase();

      final searchMatch =
          product.name.toLowerCase().contains(query) ||
          product.code.toLowerCase().contains(query) ||
          product.material.toLowerCase().contains(query);

      return categoryMatch && searchMatch;
    }).toList();
  }

  // STATISTICS

  int get totalProducts => products.length;

  int get lowStockProducts =>
      products.where((p) => p.stock > 0 && p.stock <= p.minimumStock).length;

  int get outOfStockProducts => products.where((p) => p.stock <= 0).length;

  double get totalInventoryValue =>
      products.fold(0, (sum, p) => sum + (p.price * p.stock));

  // MAIN SCREEN

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final screenWidth = MediaQuery.sizeOf(context).width;
    final isPhone = screenWidth < 600;

    return SingleChildScrollView(
      padding: EdgeInsets.all(isPhone ? 12 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildPageHeader(),
          const SizedBox(height: 24),
          _buildStatistics(),
          const SizedBox(height: 24),
          _buildFilters(),
          const SizedBox(height: 20),
          _buildProductTable(),
        ],
      ),
    );
  }

  // HEADER

  Widget _buildPageHeader() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final mobile = constraints.maxWidth < 600;

        return mobile
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _titleSection(),
                  const SizedBox(height: 16),
                  SizedBox(width: double.infinity, child: _addProductButton()),
                ],
              )
            : Row(
                children: [
                  Expanded(child: _titleSection()),
                  _addProductButton(),
                ],
              );
      },
    );
  }

  Widget _titleSection() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Products',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        SizedBox(height: 6),
        Text(
          'Manage your furniture products and pricing',
          style: TextStyle(color: AppColors.textSecondary),
        ),
      ],
    );
  }

  Widget _addProductButton() {
    return ElevatedButton.icon(
      onPressed: () => _openProductForm(),
      icon: const Icon(Icons.add),
      label: const Text('Add Product'),
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.woodBrown,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  // STATISTICS

  Widget _buildStatistics() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        final columns = width < 360
            ? 1
            : width < 600
            ? 2
            : width >= 900
            ? 4
            : 2;

        return GridView.count(
          crossAxisCount: columns,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: columns == 1
              ? 3.2
              : width < 600
              ? 1.65
              : width >= 900
              ? 3.1
              : 2.5,
          children: [
            _statCard(
              'Total Products',
              totalProducts.toString(),
              Icons.chair_outlined,
              AppColors.woodBrown,
            ),
            _statCard(
              'Low Stock',
              lowStockProducts.toString(),
              Icons.warning_amber_rounded,
              AppColors.warning,
            ),
            ValueListenableBuilder<int>(
              valueListenable: InventoryStatus.outOfStockCount,
              builder: (context, count, _) {
                return _statCard(
                  'Out of Stock',
                  count.toString(),
                  Icons.remove_shopping_cart_outlined,
                  AppColors.error,
                );
              },
            ),
            _statCard(
              'Inventory Value',
              _currency(totalInventoryValue),
              Icons.account_balance_wallet_outlined,
              AppColors.success,
            ),
          ],
        );
      },
    );
  }

  Widget _statCard(String title, String value, IconData icon, Color color) {
    final isPhone = MediaQuery.of(context).size.width < 600;

    return Container(
      padding: EdgeInsets.all(isPhone ? 10 : 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            height: isPhone ? 34 : 38,
            width: isPhone ? 34 : 38,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: isPhone ? 18 : 20),
          ),
          SizedBox(width: isPhone ? 8 : 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: isPhone ? 10 : 11,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: isPhone ? 15 : 17,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // FILTERS

  Widget _buildFilters() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Product Filters',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 15),
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 650) {
                return Column(
                  children: [
                    _searchField(),
                    const SizedBox(height: 12),
                    _categoryDropdown(),
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(flex: 2, child: _searchField()),
                  const SizedBox(width: 15),
                  Expanded(child: _categoryDropdown()),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _searchField() {
    return TextField(
      onChanged: (value) {
        setState(() {
          searchQuery = value;
        });
      },
      decoration: InputDecoration(
        hintText: 'Search product, code or material...',
        prefixIcon: const Icon(Icons.search),
        filled: true,
        fillColor: AppColors.background,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  Widget _categoryDropdown() {
    return DropdownButtonFormField<String>(
      initialValue: selectedCategory,
      decoration: InputDecoration(
        labelText: 'Category',
        filled: true,
        fillColor: AppColors.background,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      items: categories.map((category) {
        return DropdownMenuItem(value: category, child: Text(category));
      }).toList(),
      onChanged: (value) {
        if (value == null) return;

        setState(() {
          selectedCategory = value;
        });
      },
    );
  }

  // PRODUCT TABLE

  Widget _buildProductTable() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Product List',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                Text(
                  '${filteredProducts.length} products',
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          if (filteredProducts.isEmpty)
            const Padding(
              padding: EdgeInsets.all(40),
              child: Column(
                children: [
                  Icon(
                    Icons.search_off,
                    size: 50,
                    color: AppColors.textSecondary,
                  ),
                  SizedBox(height: 12),
                  Text('No products found'),
                ],
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < 750) {
                  return _mobileProductList();
                }

                return _desktopProductTable();
              },
            ),
        ],
      ),
    );
  }

  Widget _desktopProductTable() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columnSpacing: 22,
        headingRowHeight: 52,
        dataRowMinHeight: 68,
        dataRowMaxHeight: 78,
        headingRowColor: WidgetStateProperty.all(AppColors.background),
        columns: const [
          DataColumn(label: Text('Product')),
          DataColumn(label: Text('Category')),
          DataColumn(label: Text('Material')),
          DataColumn(label: Text('Dimensions')),
          DataColumn(label: Text('Product Price')),
          DataColumn(label: Text('Selling Price')),
          DataColumn(label: Text('Stock')),
          DataColumn(label: Text('Status')),
          DataColumn(label: Text('Actions')),
        ],
        rows: filteredProducts.map((product) {
          return DataRow(
            cells: [
              DataCell(
                SizedBox(
                  width: 160,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        product.code,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              DataCell(Text(product.category)),
              DataCell(Text(product.material)),
              DataCell(Text(product.dimensionsInInches)),
              DataCell(Text(_currency(product.productionCost))),
              DataCell(
                Text(
                  _currency(product.price),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),

              DataCell(Text('${product.stock} units')),
              DataCell(_stockStatus(product)),
              DataCell(_actionButtons(product)),
            ],
          );
        }).toList(),
      ),
    );
  }

  // MOBILE PRODUCT LIST

  Widget _mobileProductList() {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: filteredProducts.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final product = filteredProducts[index];

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.border)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.chair, color: AppColors.woodBrown),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product.name,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          product.code,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _actionButtons(product),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  _smallInfo(product.category),
                  _smallInfo(product.material),
                  _smallInfo(product.dimensionsInInches),
                ],
              ),
              const SizedBox(height: 12),
              _mobileInfoRow(
                'Production Cost',
                _currency(product.productionCost),
              ),
              _mobileInfoRow('Selling Price', _currency(product.price)),

              const SizedBox(height: 8),
              Row(
                children: [
                  Text('Stock: ${product.stock}'),
                  const Spacer(),
                  _stockStatus(product),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _mobileInfoRow(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 5,
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 5,
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 12,
                color: valueColor ?? AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _smallInfo(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text, style: const TextStyle(fontSize: 11)),
    );
  }

  // STOCK STATUS

  Widget _stockStatus(FurnitureProduct product) {
    final outOfStock = product.stock <= 0;
    final lowStock = product.stock > 0 && product.stock <= product.minimumStock;

    final status = outOfStock
        ? 'Out of Stock'
        : lowStock
        ? 'Low Stock'
        : 'Available';

    final color = outOfStock
        ? AppColors.error
        : lowStock
        ? AppColors.warning
        : AppColors.success;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  // ACTION BUTTONS

  Widget _actionButtons(FurnitureProduct product) {
    final isPhone = MediaQuery.sizeOf(context).width < 600;

    if (isPhone) {
      return PopupMenuButton<String>(
        tooltip: 'Product Actions',
        icon: const Icon(Icons.more_vert, color: AppColors.woodBrown),
        onSelected: (value) {
          if (value == 'view') {
            _showProductDetails(product);
          } else if (value == 'edit') {
            _openProductForm(product: product);
          } else if (value == 'delete') {
            _deleteProduct(product);
          }
        },
        itemBuilder: (context) => const [
          PopupMenuItem(
            value: 'view',
            child: Row(
              children: [
                Icon(Icons.visibility_outlined),
                SizedBox(width: 10),
                Text('View'),
              ],
            ),
          ),
          PopupMenuItem(
            value: 'edit',
            child: Row(
              children: [
                Icon(Icons.edit_outlined),
                SizedBox(width: 10),
                Text('Edit'),
              ],
            ),
          ),
          PopupMenuItem(
            value: 'delete',
            child: Row(
              children: [
                Icon(Icons.delete_outline, color: AppColors.error),
                SizedBox(width: 10),
                Text('Delete'),
              ],
            ),
          ),
        ],
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'View',
          onPressed: () => _showProductDetails(product),
          icon: const Icon(
            Icons.visibility_outlined,
            color: AppColors.woodBrown,
            size: 19,
          ),
        ),
        IconButton(
          tooltip: 'Edit',
          onPressed: () => _openProductForm(product: product),
          icon: const Icon(
            Icons.edit_outlined,
            color: AppColors.caramel,
            size: 19,
          ),
        ),
        IconButton(
          tooltip: 'Delete',
          onPressed: () => _deleteProduct(product),
          icon: const Icon(
            Icons.delete_outline,
            color: AppColors.error,
            size: 19,
          ),
        ),
      ],
    );
  }

  // ADD / EDIT PRODUCT PAGE

  Future<void> _openProductForm({FurnitureProduct? product}) async {
    final updatedProduct = await Navigator.of(context).push<FurnitureProduct>(
      MaterialPageRoute(
        builder: (context) => ProductFormScreen(
          product: product,
          businessAccounts: widget.businessAccounts,
          categories: categories
              .where((category) => category != 'All Products')
              .toList(),
        ),
      ),
    );

    if (updatedProduct == null || !mounted) return;

    final duplicate = products.any(
      (item) =>
          item.code.toLowerCase() == updatedProduct.code.toLowerCase() &&
          !identical(item, product),
    );

    if (duplicate) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Product code already exists.')),
      );
      return;
    }

    try {
      if (AppConfig.useBackend) {
        updatedProduct.categoryId ??= categoryIds[updatedProduct.category];

        final payload = {
          'code': updatedProduct.code,
          'name': updatedProduct.name,
          'categoryId': updatedProduct.categoryId,
          'material': updatedProduct.material,
          'dimensions': updatedProduct.dimensions,
          'length': updatedProduct.length,
          'width': updatedProduct.width,
          'depth': updatedProduct.depth,
          'height': updatedProduct.height,
          'categoryName': updatedProduct.category,
          'dimensionUnit': updatedProduct.dimensionUnit,
          'hsnCode': updatedProduct.hsnCode,
          'gstRate': updatedProduct.gstRate,
          'unit': updatedProduct.unit,
          'sellingPrice': updatedProduct.price,
          'productionCost': updatedProduct.productionCost,
          'minStockLevel': updatedProduct.minimumStock,
          'businessAccountIds': updatedProduct.businessAccountIds,
          'stock': updatedProduct.stock,
        };

        if (product == null) {
          await ProductsApiService.instance.createProduct(payload);
        } else {
          final id = product.id;

          if (id == null) {
            throw Exception('Product ID missing. Cannot update product.');
          }

          await ProductsApiService.instance.updateProduct(id, payload);
        }

        await _loadProducts();
      } else {
        setState(() {
          if (product == null) {
            products.add(updatedProduct);
          } else {
            final index = products.indexWhere(
              (item) => identical(item, product),
            );

            if (index != -1) {
              products[index] = updatedProduct;
            }
          }
        });

        await _saveProducts();
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            product == null
                ? 'Product added successfully.'
                : 'Product updated successfully.',
          ),
        ),
      );
    } catch (e) {
      debugPrint('Product save error: $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Unable to save product: $e')));
    }
  }

  // Future<void> _showProductDialog({FurnitureProduct? product}) async {
  //   final isEditing = product != null;

  //   final codeController = TextEditingController(text: product?.code ?? '');
  //   final nameController = TextEditingController(text: product?.name ?? '');
  //   final materialController = TextEditingController(
  //     text: product?.material ?? '',
  //   );
  //   final dimensionsController = TextEditingController(
  //     text: product?.dimensions ?? '',
  //   );
  //   final priceController = TextEditingController(
  //     text: product?.price.toString() ?? '',
  //   );
  //   final productionCostController = TextEditingController(
  //     text: product?.productionCost.toString() ?? '',
  //   );
  //   final stockController = TextEditingController(
  //     text: product?.stock.toString() ?? '0',
  //   );
  //   final minimumStockController = TextEditingController(
  //     text: product?.minimumStock.toString() ?? '5',
  //   );

  //   String category = product?.category ?? 'Sofa';

  //   try {
  //     await showDialog(
  //       context: context,
  //       builder: (dialogContext) {
  //         return StatefulBuilder(
  //           builder: (dialogContext, setDialogState) {
  //             return Dialog(
  //               backgroundColor: Colors.white,
  //               shape: RoundedRectangleBorder(
  //                 borderRadius: BorderRadius.circular(20),
  //               ),
  //               child: SizedBox(
  //                 width: 650,
  //                 child: SingleChildScrollView(
  //                   padding: const EdgeInsets.all(25),
  //                   child: Column(
  //                     crossAxisAlignment: CrossAxisAlignment.start,
  //                     children: [
  //                       Row(
  //                         children: [
  //                           Expanded(
  //                             child: Text(
  //                               isEditing ? 'Edit Product' : 'Add New Product',
  //                               style: const TextStyle(
  //                                 fontSize: 23,
  //                                 fontWeight: FontWeight.bold,
  //                               ),
  //                             ),
  //                           ),
  //                           IconButton(
  //                             onPressed: () => Navigator.pop(dialogContext),
  //                             icon: const Icon(Icons.close),
  //                           ),
  //                         ],
  //                       ),
  //                       const SizedBox(height: 8),
  //                       const Text(
  //                         'Enter furniture product information',
  //                         style: TextStyle(color: AppColors.textSecondary),
  //                       ),
  //                       const SizedBox(height: 24),

  //                       _formField(
  //                         codeController,
  //                         'Product Code',
  //                         'Example: VI-SOF-001',
  //                       ),
  //                       const SizedBox(height: 15),

  //                       _formField(
  //                         nameController,
  //                         'Product Name',
  //                         'Enter product name',
  //                       ),
  //                       const SizedBox(height: 15),

  //                       DropdownButtonFormField<String>(
  //                         initialValue: category,
  //                         decoration: _formDecoration('Category'),
  //                         items: categories
  //                             .where((c) => c != 'All Products')
  //                             .map(
  //                               (c) =>
  //                                   DropdownMenuItem(value: c, child: Text(c)),
  //                             )
  //                             .toList(),
  //                         onChanged: (value) {
  //                           if (value == null) return;

  //                           setDialogState(() {
  //                             category = value;
  //                           });
  //                         },
  //                       ),
  //                       const SizedBox(height: 15),

  //                       _formField(
  //                         materialController,
  //                         'Material',
  //                         'Teak Wood / MDF / Metal',
  //                       ),
  //                       const SizedBox(height: 15),

  //                       _formField(
  //                         dimensionsController,
  //                         'Dimensions',
  //                         'Length x Width x Height',
  //                       ),
  //                       const SizedBox(height: 15),

  //                       // PRICING DETAILS
  //                       const Text(
  //                         'Pricing Details',
  //                         style: TextStyle(
  //                           fontWeight: FontWeight.bold,
  //                           fontSize: 16,
  //                           color: AppColors.woodBrown,
  //                         ),
  //                       ),
  //                       const SizedBox(height: 12),

  //                       LayoutBuilder(
  //                         builder: (context, constraints) {
  //                           if (constraints.maxWidth < 400) {
  //                             return Column(
  //                               children: [
  //                                 _formField(
  //                                   productionCostController,
  //                                   'Production Cost (Rs.)',
  //                                   '0.00',
  //                                   keyboardType:
  //                                       const TextInputType.numberWithOptions(
  //                                         decimal: true,
  //                                       ),
  //                                 ),
  //                                 const SizedBox(height: 12),
  //                                 _formField(
  //                                   priceController,
  //                                   'Selling Price (Rs.)',
  //                                   '0.00',
  //                                   keyboardType:
  //                                       const TextInputType.numberWithOptions(
  //                                         decimal: true,
  //                                       ),
  //                                 ),
  //                               ],
  //                             );
  //                           }

  //                           return Row(
  //                             children: [
  //                               Expanded(
  //                                 child: _formField(
  //                                   productionCostController,
  //                                   'Production Cost',
  //                                   '0.00',
  //                                   keyboardType:
  //                                       const TextInputType.numberWithOptions(
  //                                         decimal: true,
  //                                       ),
  //                                 ),
  //                               ),
  //                               const SizedBox(width: 15),
  //                               Expanded(
  //                                 child: _formField(
  //                                   priceController,
  //                                   'Selling Price',
  //                                   '0.00',
  //                                   keyboardType:
  //                                       const TextInputType.numberWithOptions(
  //                                         decimal: true,
  //                                       ),
  //                                 ),
  //                               ),
  //                             ],
  //                           );
  //                         },
  //                       ),

  //                       const SizedBox(height: 15),

  //                       // STOCK DETAILS
  //                       const Text(
  //                         'Stock Details',
  //                         style: TextStyle(
  //                           fontWeight: FontWeight.bold,
  //                           fontSize: 16,
  //                           color: AppColors.woodBrown,
  //                         ),
  //                       ),
  //                       const SizedBox(height: 12),

  //                       LayoutBuilder(
  //                         builder: (context, constraints) {
  //                           if (constraints.maxWidth < 400) {
  //                             return Column(
  //                               children: [
  //                                 _formField(
  //                                   stockController,
  //                                   'Stock Quantity',
  //                                   '0',
  //                                   keyboardType: TextInputType.number,
  //                                 ),
  //                                 const SizedBox(height: 12),
  //                                 _formField(
  //                                   minimumStockController,
  //                                   'Minimum Stock Alert',
  //                                   '5',
  //                                   keyboardType: TextInputType.number,
  //                                 ),
  //                               ],
  //                             );
  //                           }

  //                           return Row(
  //                             children: [
  //                               Expanded(
  //                                 child: _formField(
  //                                   stockController,
  //                                   'Stock Quantity',
  //                                   '0',
  //                                   keyboardType: TextInputType.number,
  //                                 ),
  //                               ),
  //                               const SizedBox(width: 15),
  //                               Expanded(
  //                                 child: _formField(
  //                                   minimumStockController,
  //                                   'Minimum Stock Alert',
  //                                   '5',
  //                                   keyboardType: TextInputType.number,
  //                                 ),
  //                               ),
  //                             ],
  //                           );
  //                         },
  //                       ),

  //                       const SizedBox(height: 25),

  //                       Row(
  //                         children: [
  //                           Expanded(
  //                             child: OutlinedButton(
  //                               onPressed: () => Navigator.pop(dialogContext),
  //                               style: OutlinedButton.styleFrom(
  //                                 padding: const EdgeInsets.all(15),
  //                               ),
  //                               child: const Text('Cancel'),
  //                             ),
  //                           ),
  //                           const SizedBox(width: 12),
  //                           Expanded(
  //                             child: ElevatedButton(
  //                               onPressed: () async {
  //                                 final code = codeController.text.trim();
  //                                 final name = nameController.text.trim();

  //                                 final productionCost = double.tryParse(
  //                                   productionCostController.text.trim(),
  //                                 );
  //                                 final sellingPrice = double.tryParse(
  //                                   priceController.text.trim(),
  //                                 );
  //                                 final stock = int.tryParse(
  //                                   stockController.text.trim(),
  //                                 );
  //                                 final minimumStock = int.tryParse(
  //                                   minimumStockController.text.trim(),
  //                                 );

  //                                 // VALIDATION

  //                                 if (code.isEmpty ||
  //                                     name.isEmpty ||
  //                                     productionCost == null ||
  //                                     sellingPrice == null ||
  //                                     stock == null ||
  //                                     minimumStock == null ||
  //                                     productionCost < 0 ||
  //                                     sellingPrice < 0 ||
  //                                     stock < 0 ||
  //                                     minimumStock < 0) {
  //                                   ScaffoldMessenger.of(context).showSnackBar(
  //                                     const SnackBar(
  //                                       content: Text(
  //                                         'Please enter valid product details.',
  //                                       ),
  //                                     ),
  //                                   );
  //                                   return;
  //                                 }

  //                                 // DUPLICATE CODE VALIDATION

  //                                 final duplicate = products.any(
  //                                   (item) =>
  //                                       item.code.toLowerCase() ==
  //                                           code.toLowerCase() &&
  //                                       item.code.toLowerCase() !=
  //                                           product?.code.toLowerCase(),
  //                                 );

  //                                 if (duplicate) {
  //                                   ScaffoldMessenger.of(context).showSnackBar(
  //                                     const SnackBar(
  //                                       content: Text(
  //                                         'Product code already exists.',
  //                                       ),
  //                                     ),
  //                                   );
  //                                   return;
  //                                 }

  //                                 final updatedProduct = FurnitureProduct(
  //                                   code: code,
  //                                   name: name,
  //                                   category: category,
  //                                   material: materialController.text.trim(),
  //                                   dimensions: dimensionsController.text
  //                                       .trim(),
  //                                   price: sellingPrice,
  //                                   productionCost: productionCost,
  //                                   stock: stock,
  //                                   minimumStock: minimumStock,
  //                                 );

  //                                 try {
  //                                   if (isEditing) {
  //                                     final index = products.indexWhere(
  //                                       (item) => item.code == product.code,
  //                                     );

  //                                     if (index == -1) return;

  //                                     setState(() {
  //                                       products[index] = updatedProduct;
  //                                     });
  //                                   } else {
  //                                     setState(() {
  //                                       products.add(updatedProduct);
  //                                     });
  //                                   }

  //                                   await _saveProducts();

  //                                   if (!mounted) return;

  //                                   if (dialogContext.mounted) {
  //                                     Navigator.pop(dialogContext);
  //                                   }

  //                                   ScaffoldMessenger.of(context).showSnackBar(
  //                                     SnackBar(
  //                                       content: Text(
  //                                         isEditing
  //                                             ? 'Product updated successfully.'
  //                                             : 'Product added successfully.',
  //                                       ),
  //                                     ),
  //                                   );
  //                                 } catch (e) {
  //                                   debugPrint('Product save error: $e');

  //                                   if (!mounted) return;

  //                                   ScaffoldMessenger.of(context).showSnackBar(
  //                                     const SnackBar(
  //                                       content: Text(
  //                                         'Unable to save product. Please try again.',
  //                                       ),
  //                                     ),
  //                                   );
  //                                 }
  //                               },
  //                               style: ElevatedButton.styleFrom(
  //                                 backgroundColor: AppColors.woodBrown,
  //                                 foregroundColor: Colors.white,
  //                                 padding: const EdgeInsets.all(15),
  //                               ),
  //                               child: Text(
  //                                 isEditing ? 'Update Product' : 'Save Product',
  //                               ),
  //                             ),
  //                           ),
  //                         ],
  //                       ),
  //                     ],
  //                   ),
  //                 ),
  //               ),
  //             );
  //           },
  //         );
  //       },
  //     );
  //   } finally {
  //     codeController.dispose();
  //     nameController.dispose();
  //     materialController.dispose();
  //     dimensionsController.dispose();
  //     priceController.dispose();
  //     productionCostController.dispose();
  //     stockController.dispose();
  //     minimumStockController.dispose();
  //   }
  // }

  // FORM FIELD

  // Widget _formField(
  //   TextEditingController controller,
  //   String label,
  //   String hint, {
  //   TextInputType keyboardType = TextInputType.text,
  // }) {
  //   return TextField(
  //     controller: controller,
  //     keyboardType: keyboardType,
  //     decoration: _formDecoration(label, hint: hint),
  //   );
  // }

  // InputDecoration _formDecoration(String label, {String? hint}) {
  //   return InputDecoration(
  //     labelText: label,
  //     hintText: hint,
  //     filled: true,
  //     fillColor: AppColors.background,
  //     border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
  //   );
  // }

  // PRODUCT DETAILS

  void _showProductDetails(FurnitureProduct product) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Text(product.name),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _detailRow('Product Code', product.code),
                  _detailRow('Category', product.category),
                  _detailRow('Material', product.material),
                  _detailRow('Dimensions', product.dimensionsInInches),
                  const Divider(),
                  _detailRow(
                    'Product Price',
                    _currency(product.productionCost),
                  ),
                  _detailRow('Selling Price', _currency(product.price)),

                  const Divider(),
                  _detailRow('Stock', '${product.stock} units'),
                  _detailRow('Minimum Stock', '${product.minimumStock} units'),
                  const SizedBox(height: 8),
                  _stockStatus(product),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  Widget _detailRow(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: valueColor ?? AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // DELETE PRODUCT

  Future<void> _deleteProduct(FurnitureProduct product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete Product?'),
          content: Text('Are you sure you want to delete "${product.name}"?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: Colors.white,
              ),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    try {
      if (AppConfig.useBackend) {
        final productId = product.id;
        if (productId == null) {
          throw StateError('Product ID is missing.');
        }
        await ProductsApiService.instance.deleteProduct(productId);
        await _loadProducts();
      } else {
        final index = products.indexWhere((item) => item.code == product.code);

        if (index == -1) return;

        setState(() {
          products.removeAt(index);
        });

        await _saveProducts();
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Product deleted successfully.')),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Unable to delete product: $e')));
    }
  }
  // CURRENCY FORMAT

  String _currency(double value) {
    return 'Rs. ${value.toStringAsFixed(0)}';
  }
}

// =====================================================
// PRODUCT FORM PAGE - ADD AND EDIT
// =====================================================

class ProductFormScreen extends StatefulWidget {
  final FurnitureProduct? product;
  final List<String> categories;
  final List<BusinessAccount> businessAccounts;

  const ProductFormScreen({
    super.key,
    this.product,
    required this.categories,
    required this.businessAccounts,
  });
  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final Set<int> selectedBusinessAccountIds = {};

  late final TextEditingController codeController;
  late final TextEditingController nameController;
  late final TextEditingController materialController;
  late final TextEditingController lengthController;
  late final TextEditingController widthController;
  late final TextEditingController depthController;
  late final TextEditingController heightController;
  final TextEditingController newCategoryController = TextEditingController();
  bool addingCategory = false;

  late String selectedDimensionUnit;
  late final TextEditingController hsnCodeController;
  late final TextEditingController productionCostController;
  late final TextEditingController priceController;
  late final TextEditingController stockController;
  late final TextEditingController minimumStockController;

  late String selectedCategory;

  bool get isEditing => widget.product != null;

  @override
  void initState() {
    super.initState();

    final product = widget.product;

    if (product != null) {
      selectedBusinessAccountIds.addAll(product.businessAccountIds);
    } else {
      final scopedId = int.tryParse(ApiClient.instance.accountScope ?? '');
      if (scopedId != null &&
          widget.businessAccounts.any((a) => a.id == scopedId)) {
        selectedBusinessAccountIds.add(scopedId);
      }
    }

    codeController = TextEditingController(text: product?.code ?? '');

    nameController = TextEditingController(text: product?.name ?? '');

    materialController = TextEditingController(text: product?.material ?? '');

    final dimensionValues = RegExp(r'\d+(?:\.\d+)?')
        .allMatches(product?.dimensions ?? '')
        .map((match) => double.parse(match.group(0)!))
        .toList();

    final legacyUnit =
        RegExp(
          r'\bft\b',
          caseSensitive: false,
        ).hasMatch(product?.dimensions ?? '')
        ? 'inches'
        : RegExp(
            r'\bin(?:ches)?\b',
            caseSensitive: false,
          ).hasMatch(product?.dimensions ?? '')
        ? 'inches'
        : 'cm';

    final hasNewDimensions =
        product?.length != null &&
        product?.width != null &&
        product?.height != null;

    selectedDimensionUnit = hasNewDimensions
        ? product!.dimensionUnit
        : legacyUnit;

    double? oldValue(int index) {
      if (dimensionValues.length != 3) return null;

      final value = dimensionValues[index];

      if (legacyUnit == 'inches' &&
          RegExp(
            r'\bft\b',
            caseSensitive: false,
          ).hasMatch(product?.dimensions ?? '')) {
        return value * 12;
      }

      return value;
    }

    lengthController = TextEditingController(
      text: (product?.length ?? oldValue(0))?.toString() ?? '',
    );

    widthController = TextEditingController(
      text: (product?.width ?? oldValue(1))?.toString() ?? '',
    );

    depthController = TextEditingController(
      text: product?.depth?.toString() ?? '',
    );

    heightController = TextEditingController(
      text: (product?.height ?? oldValue(2))?.toString() ?? '',
    );
    hsnCodeController = TextEditingController(text: product?.hsnCode ?? '');

    productionCostController = TextEditingController(
      text: product?.productionCost.toString() ?? '0',
    );

    priceController = TextEditingController(
      text: product?.price.toString() ?? '',
    );

    stockController = TextEditingController(
      text: product?.stock.toString() ?? '0',
    );

    minimumStockController = TextEditingController(
      text: product?.minimumStock.toString() ?? '5',
    );

    final realCategories =
        widget.categories.where((c) => c != 'All Products').toList();
    selectedCategory =
        product?.category ?? (realCategories.isNotEmpty ? realCategories.first : '');
    // No category exists yet (fresh DB) -> start with the "new category" box.
    addingCategory = selectedCategory.isEmpty;
  }

  @override
  void dispose() {
    codeController.dispose();
    nameController.dispose();
    materialController.dispose();
    lengthController.dispose();
    widthController.dispose();
    depthController.dispose();
    heightController.dispose();
    newCategoryController.dispose();
    hsnCodeController.dispose();
    productionCostController.dispose();
    priceController.dispose();
    stockController.dispose();
    minimumStockController.dispose();

    super.dispose();
  }

  String? _requiredValidator(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'This field is required';
    }

    return null;
  }

  String? _numberValidator(String? value, {required bool integer}) {
    if (value == null || value.trim().isEmpty) {
      return 'This field is required';
    }

    if (integer) {
      final number = int.tryParse(value.trim());

      if (number == null || number < 0) {
        return 'Enter a valid whole number';
      }
    } else {
      final number = double.tryParse(value.trim());

      if (number == null || number < 0) {
        return 'Enter a valid amount';
      }
    }

    return null;
  }

  InputDecoration _decoration(String label, {String? hint, IconData? icon}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: icon == null ? null : Icon(icon),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.woodBrown, width: 1.5),
      ),
    );
  }

  Widget _textField({
    required TextEditingController controller,
    required String label,
    String? hint,
    IconData? icon,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      validator: validator ?? _requiredValidator,
      decoration: _decoration(label, hint: hint, icon: icon),
    );
  }

  Widget _sectionTitle(String title, String subtitle, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.woodBrown.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: AppColors.woodBrown),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _formCard({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 600 ? 16 : 22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }

  Widget _twoColumnFields(Widget first, Widget second) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 550) {
          return Column(children: [first, const SizedBox(height: 16), second]);
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: first),
            const SizedBox(width: 16),
            Expanded(child: second),
          ],
        );
      },
    );
  }

  void _saveProduct() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (addingCategory && newCategoryController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter the new category name.')),
      );
      return;
    }

    final length = double.tryParse(lengthController.text.trim());
    final width = double.tryParse(widthController.text.trim());
    final depth = double.tryParse(depthController.text.trim());
    final height = double.tryParse(heightController.text.trim());

    final dimensionParts = [
      if (length != null) 'L: $length',
      if (width != null) 'W: $width',
      if (depth != null) 'D: $depth',
      if (height != null) 'H: $height',
    ];

    final product = FurnitureProduct(
      code: codeController.text.trim(),
      name: nameController.text.trim(),
      category: addingCategory
          ? newCategoryController.text.trim()
          : selectedCategory,
      material: materialController.text.trim(),

      // Keep the old dimensions text field for compatibility.
      dimensions: dimensionParts.isEmpty
          ? ''
          : '${dimensionParts.join(' x ')} $selectedDimensionUnit',

      // Save the new separate dimension values.
      length: length,
      width: width,
      depth: depth,
      height: height,
      dimensionUnit: selectedDimensionUnit,

      hsnCode: hsnCodeController.text.trim(),
      productionCost: double.parse(productionCostController.text.trim()),
      price: double.parse(priceController.text.trim()),
      stock: int.parse(stockController.text.trim()),
      minimumStock: int.parse(minimumStockController.text.trim()),
      businessAccountIds: selectedBusinessAccountIds.toList(),
    );

    Navigator.of(context).pop(product);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        title: Text(
          isEditing ? 'Edit Product' : 'Add New Product',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.border),
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(
                    MediaQuery.sizeOf(context).width < 600 ? 14 : 24,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 900),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isEditing
                                ? 'Update product information'
                                : 'Create a new furniture product',
                            style: const TextStyle(
                              fontSize: 23,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Enter the product details, pricing and stock information below.',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                          const SizedBox(height: 24),

                          // PRODUCT INFORMATION
                          _formCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _sectionTitle(
                                  'Product Information',
                                  'Basic furniture product details',
                                  Icons.chair_outlined,
                                ),
                                _twoColumnFields(
                                  _textField(
                                    controller: codeController,
                                    label: 'Product Code',
                                    hint: 'Example: VI-SOF-001',
                                    icon: Icons.qr_code,
                                  ),
                                  _textField(
                                    controller: nameController,
                                    label: 'Product Name',
                                    hint: 'Enter product name',
                                    icon: Icons.inventory_2_outlined,
                                  ),
                                ),
                                const SizedBox(height: 16),

                                DropdownButtonFormField<String>(
                                  initialValue: addingCategory
                                      ? '__new__'
                                      : (widget.categories.contains(selectedCategory)
                                          ? selectedCategory
                                          : null),
                                  decoration: _decoration(
                                    'Category',
                                    icon: Icons.category_outlined,
                                  ),
                                  items: [
                                    ...widget.categories
                                        .where((c) => c != 'All Products')
                                        .map((category) {
                                      return DropdownMenuItem<String>(
                                        value: category,
                                        child: Text(category),
                                      );
                                    }),
                                    const DropdownMenuItem<String>(
                                      value: '__new__',
                                      child: Text('+ Add new category'),
                                    ),
                                  ],
                                  onChanged: (value) {
                                    if (value == null) return;

                                    setState(() {
                                      if (value == '__new__') {
                                        addingCategory = true;
                                      } else {
                                        addingCategory = false;
                                        selectedCategory = value;
                                      }
                                    });
                                  },
                                ),
                                if (addingCategory) ...[
                                  const SizedBox(height: 12),
                                  _textField(
                                    controller: newCategoryController,
                                    label: 'New Category Name',
                                    hint: 'Example: Wardrobe',
                                    icon: Icons.add_circle_outline,
                                  ),
                                ],
                                const SizedBox(height: 16),

                                _textField(
                                  controller: materialController,
                                  label: 'Material',
                                  hint: 'Teak Wood / MDF / Metal',
                                  icon: Icons.texture,
                                ),

                                const SizedBox(height: 16),

                                const Text(
                                  'Select Business Accounts',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),

                                const SizedBox(height: 8),

                                ...widget.businessAccounts.map((account) {
                                  return Material(
                                    type: MaterialType.transparency,
                                    child: CheckboxListTile(
                                      contentPadding: EdgeInsets.zero,
                                      title: Text(account.name),
                                      value: selectedBusinessAccountIds
                                          .contains(account.id),
                                      onChanged: (checked) {
                                        setState(() {
                                          if (checked == true) {
                                            selectedBusinessAccountIds.add(
                                              account.id,
                                            );
                                          } else {
                                            selectedBusinessAccountIds.remove(
                                              account.id,
                                            );
                                          }
                                        });
                                      },
                                    ),
                                  );
                                }),

                                const SizedBox(height: 16),

                                const Text(
                                  'Product Dimensions',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),

                                const SizedBox(height: 12),

                                LayoutBuilder(
                                  builder: (context, constraints) {
                                    final fieldWidth =
                                        constraints.maxWidth < 520
                                            ? (constraints.maxWidth - 12) / 2
                                            : (constraints.maxWidth - 36) / 4;

                                    return Wrap(
                                      spacing: 12,
                                      runSpacing: 12,
                                      children: [
                                        SizedBox(
                                          width: fieldWidth,
                                          child: _textField(
                                            controller: lengthController,
                                            label: 'Length',
                                            hint: 'Length',
                                            icon: Icons.straighten,
                                            keyboardType:
                                                const TextInputType.numberWithOptions(
                                                  decimal: true,
                                                ),
                                            validator: (value) {
                                              if (value == null ||
                                                  value.trim().isEmpty)
                                                return null;
                                              return _numberValidator(
                                                value,
                                                integer: false,
                                              );
                                            },
                                          ),
                                        ),
                                        SizedBox(
                                          width: fieldWidth,
                                          child: _textField(
                                            controller: widthController,
                                            label: 'Width',
                                            hint: 'Width',
                                            icon: Icons.width_normal,
                                            keyboardType:
                                                const TextInputType.numberWithOptions(
                                                  decimal: true,
                                                ),
                                            validator: (value) {
                                              if (value == null ||
                                                  value.trim().isEmpty)
                                                return null;
                                              return _numberValidator(
                                                value,
                                                integer: false,
                                              );
                                            },
                                          ),
                                        ),
                                        SizedBox(
                                          width: fieldWidth,
                                          child: _textField(
                                            controller: depthController,
                                            label: 'Depth',
                                            hint: 'Depth',
                                            icon: Icons.swap_horiz,
                                            keyboardType:
                                                const TextInputType.numberWithOptions(
                                                  decimal: true,
                                                ),
                                            validator: (value) {
                                              if (value == null ||
                                                  value.trim().isEmpty)
                                                return null;
                                              return _numberValidator(
                                                value,
                                                integer: false,
                                              );
                                            },
                                          ),
                                        ),
                                        SizedBox(
                                          width: fieldWidth,
                                          child: _textField(
                                            controller: heightController,
                                            label: 'Height',
                                            hint: 'Height',
                                            icon: Icons.height,
                                            keyboardType:
                                                const TextInputType.numberWithOptions(
                                                  decimal: true,
                                                ),
                                            validator: (value) {
                                              if (value == null ||
                                                  value.trim().isEmpty)
                                                return null;
                                              return _numberValidator(
                                                value,
                                                integer: false,
                                              );
                                            },
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),

                                const SizedBox(height: 16),

                                DropdownButtonFormField<String>(
                                  initialValue: selectedDimensionUnit,
                                  decoration: _decoration(
                                    'Dimension Unit',
                                    icon: Icons.straighten,
                                  ),
                                  items: const [
                                    DropdownMenuItem(
                                      value: 'cm',
                                      child: Text('Centimeters (cm)'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'inches',
                                      child: Text('Inches'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'feet',
                                      child: Text('Feet (ft)'),
                                    ),
                                  ],
                                  onChanged: (value) {
                                    if (value == null) return;

                                    setState(() {
                                      selectedDimensionUnit = value;
                                    });
                                  },
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 20),

                          const SizedBox(height: 16),

                          _textField(
                            controller: hsnCodeController,

                            label: 'HSN Code',

                            hint: 'Enter product HSN code',

                            icon: Icons.confirmation_number_outlined,

                            validator: _requiredValidator,
                          ),

                          // PRICING INFORMATION
                          _formCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _sectionTitle(
                                  'Pricing Details',
                                  'Production cost and selling price',
                                  Icons.currency_rupee,
                                ),
                                _twoColumnFields(
                                  _textField(
                                    controller: productionCostController,
                                    label: 'Product Price (Rs.)',
                                    hint: 'Enter product price',
                                    icon: Icons.factory_outlined,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    validator: (value) {
                                      if (value == null || value.trim().isEmpty)
                                        return null;
                                      return _numberValidator(
                                        value,
                                        integer: false,
                                      );
                                    },
                                  ),
                                  _textField(
                                    controller: priceController,
                                    label: 'Selling Price (Rs.)',
                                    hint: 'Enter selling price',
                                    icon: Icons.sell_outlined,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    validator: (value) =>
                                        _numberValidator(value, integer: false),
                                  ),
                                ),
                                const SizedBox(height: 16),
                              ],
                            ),
                          ),

                          const SizedBox(height: 20),

                          // STOCK INFORMATION
                          _formCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _sectionTitle(
                                  'Stock Details',
                                  'Available quantity and low-stock alert',
                                  Icons.warehouse_outlined,
                                ),
                                _twoColumnFields(
                                  _textField(
                                    controller: stockController,
                                    label: 'Stock Quantity',
                                    hint: 'Enter available stock',
                                    icon: Icons.inventory_outlined,
                                    keyboardType: TextInputType.number,
                                    validator: (value) =>
                                        _numberValidator(value, integer: true),
                                  ),
                                  _textField(
                                    controller: minimumStockController,
                                    label: 'Minimum Stock Alert',
                                    hint: 'Example: 5',
                                    icon: Icons.warning_amber_outlined,
                                    keyboardType: TextInputType.number,
                                    validator: (value) =>
                                        _numberValidator(value, integer: true),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 24),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // BOTTOM ACTION BAR
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 16,
                ),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: AppColors.border)),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 900),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              Navigator.of(context).pop();
                            },
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 17),
                              foregroundColor: AppColors.textPrimary,
                              side: const BorderSide(color: AppColors.border),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(11),
                              ),
                            ),
                            child: const Text('Cancel'),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _saveProduct,
                            icon: Icon(
                              isEditing ? Icons.save_outlined : Icons.add,
                            ),
                            label: Text(
                              isEditing ? 'Update Product' : 'Save Product',
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.woodBrown,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 17),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(11),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
