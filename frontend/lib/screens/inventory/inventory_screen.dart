import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/app_colors.dart';
import '../../models/auth/app_user.dart';
import '../../core/services/product_inventory_store.dart';
import '../../services/api_helpers.dart';
import '../../services/raw_materials/raw_materials_api_service.dart';
import '../../services/inventory/inventory_api_service.dart';
import '../../core/network/api_client.dart';
import '../../core/services/inventory_status.dart';

class InventoryItem {
  String code;
  int productId;
  int businessAccountId;
  String businessAccountName;
  String name;
  String category;
  String type;
  String unit;
  int quantity;
  int minimumStock;
  double unitPrice;
  String branch;

  InventoryItem({
    required this.code,
    this.productId = 0,
    this.businessAccountId = 0,
    this.businessAccountName = '',
    required this.name,
    required this.category,
    required this.type,
    required this.unit,
    required this.quantity,
    required this.minimumStock,
    required this.unitPrice,
    required this.branch,
  });
}

class StockMovement {
  String movementId;
  String productName;
  String movementType;
  int quantity;
  String date;
  String branch;
  String reference;
  String remarks;

  StockMovement({
    required this.movementId,
    required this.productName,
    required this.movementType,
    required this.quantity,
    required this.date,
    required this.branch,
    required this.reference,
    required this.remarks,
  });
}

class InventoryScreen extends StatefulWidget {
  final ValueChanged<int>? onLowStockChanged;
  final List<BusinessAccount> businessAccounts;

  const InventoryScreen({
    super.key,
    this.onLowStockChanged,
    this.businessAccounts = const [],
  });
  static Future<int> getSavedOutOfStockCount() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final Map<String, int> quantities = {};

      // Load saved inventory quantities.
      final savedData = prefs.getString('inventory_data');

      if (savedData != null) {
        final List<dynamic> decodedData = jsonDecode(savedData);

        for (final item in decodedData) {
          final code = item['code']?.toString();
          final quantity = apiInt(item['quantity']);

          if (code != null) {
            quantities[code] = quantity;
          }
        }
      }

      // Finished Furniture stock comes from Products storage.
      final sharedProducts = await ProductInventoryStore.loadProducts();

      for (final product in sharedProducts) {
        quantities[product.code] = product.stock;
      }

      return quantities.values.where((quantity) => quantity == 0).length;
    } catch (e) {
      debugPrint('Sidebar stock check error: $e');
      return 0;
    }
  }

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  String selectedTab = 'Overview';
  String selectedCategory = 'All';
  String selectedStockStatus = 'All';
  String searchQuery = '';

  int? selectedBusinessAccountId;
  String? selectedBusinessAccountName;

  List<Map<String, dynamic>> rawMaterials = [];
  bool isRawMaterialsLoading = false;
  String? rawMaterialsError;

  final List<String> tabs = [
    'Overview',
    'Stock',
    'Stock In',
    'Stock Out',
    'Transfers',
    'Movements',
    'Raw Materials',
  ];

  final List<String> categories = [
    'All',
    'Finished Furniture',
    'Raw Materials',
    'Hardware',
    'Accessories',
  ];

  final List<InventoryItem> inventoryItems = [
    InventoryItem(
      code: 'FG-SOF-001',
      name: 'Premium 3 Seater Sofa',
      category: 'Sofa',
      type: 'Finished Furniture',
      unit: 'Pieces',
      quantity: 12,
      minimumStock: 5,
      unitPrice: 45001,
      branch: 'Main Branch',
    ),
    InventoryItem(
      code: 'FG-CHR-001',
      name: 'Classic Wooden Chair',
      category: 'Chair',
      type: 'Finished Furniture',
      unit: 'Pieces',
      quantity: 25,
      minimumStock: 10,
      unitPrice: 8500,
      branch: 'Main Branch',
    ),
    InventoryItem(
      code: 'FG-TBL-001',
      name: 'Dining Table - 6 Seater',
      category: 'Table',
      type: 'Finished Furniture',
      unit: 'Pieces',
      quantity: 8,
      minimumStock: 4,
      unitPrice: 32000,
      branch: 'Main Branch',
    ),
    InventoryItem(
      code: 'FG-BED-001',
      name: 'King Size Wooden Bed',
      category: 'Bed',
      type: 'Finished Furniture',
      unit: 'Pieces',
      quantity: 4,
      minimumStock: 5,
      unitPrice: 55001,
      branch: 'Main Branch',
    ),
    InventoryItem(
      code: 'RM-WOD-001',
      name: 'Teak Wood',
      category: 'Wood',
      type: 'Raw Materials',
      unit: 'CFT',
      quantity: 45,
      minimumStock: 20,
      unitPrice: 1800,
      branch: 'Main Branch',
    ),
    InventoryItem(
      code: 'RM-PLY-001',
      name: 'Plywood Sheets',
      category: 'Plywood',
      type: 'Raw Materials',
      unit: 'Sheets',
      quantity: 3,
      minimumStock: 10,
      unitPrice: 1200,
      branch: 'Main Branch',
    ),
    InventoryItem(
      code: 'RM-FOM-001',
      name: 'Premium Foam',
      category: 'Foam',
      type: 'Raw Materials',
      unit: 'Blocks',
      quantity: 8,
      minimumStock: 15,
      unitPrice: 2500,
      branch: 'Main Branch',
    ),
    InventoryItem(
      code: 'RM-FAB-001',
      name: 'Sofa Fabric',
      category: 'Fabric',
      type: 'Raw Materials',
      unit: 'Meters',
      quantity: 120,
      minimumStock: 50,
      unitPrice: 450,
      branch: 'Main Branch',
    ),
    InventoryItem(
      code: 'HW-SCR-001',
      name: 'Wood Screws',
      category: 'Hardware',
      type: 'Hardware',
      unit: 'Boxes',
      quantity: 18,
      minimumStock: 5,
      unitPrice: 350,
      branch: 'Main Branch',
    ),
    InventoryItem(
      code: 'AC-POL-001',
      name: 'Wood Polish',
      category: 'Accessories',
      type: 'Accessories',
      unit: 'Litres',
      quantity: 2,
      minimumStock: 5,
      unitPrice: 600,
      branch: 'Main Branch',
    ),
  ];

  final List<StockMovement> movements = [];
  List<InventoryItem> get filteredItems {
    return inventoryItems.where((item) {
      final categoryMatch =
          selectedCategory == 'All' || item.type == selectedCategory;

      final searchMatch =
          item.name.toLowerCase().contains(searchQuery.toLowerCase()) ||
          item.code.toLowerCase().contains(searchQuery.toLowerCase()) ||
          item.category.toLowerCase().contains(searchQuery.toLowerCase());

      bool statusMatch = true;

      if (selectedStockStatus == 'Low Stock') {
        statusMatch = item.quantity > 0 && item.quantity <= item.minimumStock;
      } else if (selectedStockStatus == 'Out of Stock') {
        statusMatch = item.quantity == 0;
      } else if (selectedStockStatus == 'Available') {
        statusMatch = item.quantity > item.minimumStock;
      }

      return categoryMatch && searchMatch && statusMatch;
    }).toList();
  }

  int get totalItems =>
      finishedGoodsCount + rawMaterialsCount + hardwareCount + accessoriesCount;

  int get totalQuantity =>
      inventoryItems.fold(0, (sum, item) => sum + item.quantity);

  int get lowStockCount => inventoryItems
      .where((item) => item.quantity > 0 && item.quantity <= item.minimumStock)
      .length;

  @override
  void initState() {
    super.initState();
    if (widget.businessAccounts.isNotEmpty) {
      final scopedId = int.tryParse(ApiClient.instance.accountScope ?? '');
      final activeAccount = widget.businessAccounts.firstWhere(
        (a) => a.id == scopedId,
        orElse: () => widget.businessAccounts.first,
      );
      selectedBusinessAccountId = activeAccount.id;
      selectedBusinessAccountName = activeAccount.name;
      debugPrint(
        'Selected Inventory Business Account ID: $selectedBusinessAccountId',
      );
    }

    _loadInventoryData();
    _loadMovements();
    _loadRawMaterials();
  }

  Future<void> _loadRawMaterials() async {
    if (mounted) {
      setState(() {
        isRawMaterialsLoading = true;
        rawMaterialsError = null;
      });
    }

    try {
      final data = await RawMaterialsApiService.instance.fetchMaterials();
      if (!mounted) return;

      setState(() {
        rawMaterials = data;
        isRawMaterialsLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        rawMaterialsError = e.toString();
        isRawMaterialsLoading = false;
      });
    }
  }

  static const String _inventoryStorageKey = 'inventory_data';

  Future<void> _saveInventoryData() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final inventoryData = inventoryItems.map((item) {
        return {'code': item.code, 'quantity': item.quantity};
      }).toList();

      await prefs.setString(_inventoryStorageKey, jsonEncode(inventoryData));

      // Sync finished furniture stock with Products screen.
      final sharedProducts = await ProductInventoryStore.loadProducts();

      if (sharedProducts.isNotEmpty) {
        final updatedProducts = sharedProducts.map((product) {
          final matchingItems = inventoryItems.where(
            (item) =>
                item.type == 'Finished Furniture' && item.code == product.code,
          );

          if (matchingItems.isEmpty) {
            return product;
          }

          return SharedFurnitureProduct(
            code: product.code,
            name: product.name,
            category: product.category,
            material: product.material,
            dimensions: product.dimensions,
            price: product.price,
            stock: matchingItems.first.quantity,
            minimumStock: product.minimumStock,
          );
        }).toList();

        await ProductInventoryStore.saveProducts(updatedProducts);
      }

      debugPrint('Inventory and Products data saved successfully');
    } catch (e) {
      debugPrint('Inventory save error: $e');
    }
  }

  Future<void> _loadInventoryData() async {
    debugPrint('LOAD INVENTORY FUNCTION STARTED');
    try {
      final data = await InventoryApiService.instance.fetchInventory(
        search: searchQuery,
      );
      debugPrint('INVENTORY API DATA: $data');

      final loadedItems = data.map((item) {
        return InventoryItem(
          productId: apiInt(item['productId']),
          businessAccountId: apiInt(item['businessAccountId']),
          code: apiStr(item['code']),
          name: apiStr(item['name']),
          category: apiStr(item['category']),
          type: () {
            final value = item['inventoryType']?.toString().toLowerCase() ?? '';
            switch (value) {
              case 'finished_furniture':
              case 'finished furniture':
                return 'Finished Furniture';
              case 'hardware':
                return 'Hardware';
              case 'accessories':
                return 'Accessories';
              case 'raw_materials':
              case 'raw materials':
                return 'Raw Materials';
              default:
                return value;
            }
          }(),
          unit: item['unit']?.toString() ?? 'Pc(s)',
          quantity: apiInt(item['quantity']),
          minimumStock: apiInt(item['minLevel']),
          unitPrice: apiDouble(item['sellingPrice']),
          branch: apiStr(item['businessAccountName']),
          businessAccountName: apiStr(item['businessAccountName']),
        );
      }).toList();

      if (!mounted) return;

      setState(() {
        inventoryItems
          ..clear()
          ..addAll(loadedItems);
      });

      _notifyLowStockChanged();
    } catch (e) {
      debugPrint('Inventory load error: $e');

      if (mounted) {
        _notifyLowStockChanged();
        _showMessage('Unable to load inventory: $e');
      }
    }
  }

  Future<void> _loadMovements() async {
    try {
      final data = await InventoryApiService.instance.fetchMovements();

      final loadedMovements = data.map((item) {
        final quantity = apiDouble(item['quantity']);
        final direction = apiStr(item['direction']);

        return StockMovement(
          movementId: item['id'].toString(),
          productName: item['productName']?.toString() ?? '',
          movementType: direction == 'in' ? 'Stock In' : 'Stock Out',
          quantity: quantity.abs().toInt(),
          date: item['createdAt']?.toString() ?? '',
          branch: item['businessAccountName']?.toString() ?? '',
          reference: item['refId']?.toString() ?? '',
          remarks: item['notes']?.toString() ?? '',
        );
      }).toList();

      if (!mounted) return;

      setState(() {
        movements
          ..clear()
          ..addAll(loadedMovements);
      });
    } catch (e) {
      debugPrint('Movement load error: $e');
    }
  }

  void _notifyLowStockChanged() {
    if (!mounted) return;

    // Keep the Products card and sidebar indicator in sync with Inventory.
    InventoryStatus.hasOutOfStock.value = inventoryItems.any(
      (item) => item.quantity == 0,
    );
    InventoryStatus.outOfStockCount.value = outOfStockCount;
    widget.onLowStockChanged?.call(outOfStockCount);
  }

  int get outOfStockCount {
    final outOfStockProductIds = inventoryItems
        .where((item) => item.quantity == 0)
        .map((item) => item.productId)
        .toSet();

    return outOfStockProductIds.length;
  }

  double get totalStockValue => inventoryItems.fold(
    0,
    (sum, item) => sum + (item.quantity * item.unitPrice),
  );

  int get finishedGoodsCount => inventoryItems
      .where((item) => item.type.toLowerCase() == 'finished furniture')
      .length;

  int get rawMaterialsCount => rawMaterials.length;

  int get hardwareCount => inventoryItems
      .where((item) => item.type.toLowerCase() == 'hardware')
      .length;

  int get accessoriesCount => inventoryItems
      .where((item) => item.type.toLowerCase() == 'accessories')
      .length;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(),
          const SizedBox(height: 24),
          if (selectedTab != 'Raw Materials') ...[
            _buildStatistics(),
            const SizedBox(height: 24),
          ],
          _buildTabs(),
          const SizedBox(height: 20),
          _buildTabContent(),
        ],
      ),
    );
  }

  // =====================================================
  // HEADER
  // =====================================================

  Widget _buildHeader() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 600;

        if (isMobile) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _headerTitle(),
              const SizedBox(height: 12),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: selectedTab == 'Raw Materials'
                    ? const <Widget>[]
                    : [_stockInButton(), _stockOutButton()],
              ),
            ],
          );
        }

        return Row(
          children: [
            Expanded(child: _headerTitle()),
            const SizedBox(width: 16),
            if (selectedTab != 'Raw Materials') ...[
              _stockInButton(),
              const SizedBox(width: 10),
              _stockOutButton(),
            ],
          ],
        );
      },
    );
  }

  Widget _headerTitle() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Inventory Management',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        SizedBox(height: 6),
        Text(
          'Monitor furniture, raw materials and stock movements',
          style: TextStyle(color: AppColors.textSecondary),
        ),
      ],
    );
  }

  Widget _stockInButton() {
    return ElevatedButton.icon(
      onPressed: () => _showStockDialog(isStockIn: true),
      icon: const Icon(Icons.add),
      label: const Text('Stock In'),
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.success,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget _stockOutButton() {
    return ElevatedButton.icon(
      onPressed: () => _showStockDialog(isStockIn: false),
      icon: const Icon(Icons.remove),
      label: const Text('Stock Out'),
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.woodBrown,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  // =====================================================
  // STATISTICS
  // =====================================================

  Widget _buildStatistics() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = MediaQuery.of(context).size.width;
        final columns = screenWidth >= 1100 ? 4 : 2;
        final isPhone = screenWidth < 600;

        return GridView.count(
          crossAxisCount: columns,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: isPhone ? 10 : 14,
          mainAxisSpacing: isPhone ? 10 : 14,
          childAspectRatio: screenWidth >= 1100 ? 3.1 : (isPhone ? 1.9 : 2.5),
          children: [
            _statCard(
              'Total Products',
              totalItems.toString(),
              Icons.inventory_2_outlined,
              AppColors.woodBrown,
            ),
            _statCard(
              'Available Stock',
              totalQuantity.toString(),
              Icons.warehouse_outlined,
              AppColors.success,
            ),
            _statCard(
              'Low Stock',
              lowStockCount.toString(),
              Icons.warning_amber_rounded,
              AppColors.warning,
            ),
            _statCard(
              'Out of Stock',
              outOfStockCount.toString(),
              Icons.remove_shopping_cart_outlined,
              AppColors.error,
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
              color: color.withOpacity(0.12),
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

  // =====================================================
  // TABS
  // =====================================================

  Widget _buildTabs() {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(14),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: tabs.map((tab) {
            final isSelected = selectedTab == tab;

            return Padding(
              padding: const EdgeInsets.only(right: 5),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  setState(() {
                    selectedTab = tab;
                  });
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 17,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.woodBrown
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    tab,
                    style: TextStyle(
                      color: isSelected
                          ? Colors.white
                          : AppColors.textSecondary,
                      fontWeight: isSelected
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  // =====================================================
  // TAB CONTENT
  // =====================================================

  Widget _buildTabContent() {
    switch (selectedTab) {
      case 'Overview':
        return _buildOverview();

      case 'Stock':
        return _buildStockList();

      case 'Stock In':
        return _buildMovementList('Stock In');

      case 'Stock Out':
        return _buildMovementList('Stock Out');

      case 'Raw Materials':
        return _buildRawMaterials();

      case 'Transfers':
        return _buildTransferScreen();

      case 'Movements':
        return _buildMovementHistory();

      default:
        return _buildOverview();
    }
  }

  Future<void> _showRawMaterialDialog({Map<String, dynamic>? material}) async {
    final codeController = TextEditingController(
      text: material?['code']?.toString() ?? '',
    );
    final nameController = TextEditingController(
      text: material?['name']?.toString() ?? '',
    );
    final categoryController = TextEditingController(
      text: material?['category']?.toString() ?? '',
    );
    final dimensionsController = TextEditingController(
      text: material?['dimensions']?.toString() ?? '',
    );
    final unitController = TextEditingController(
      text: material?['unit']?.toString() ?? '',
    );

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          material == null ? 'Add Raw Material' : 'Edit Raw Material',
        ),
        content: SizedBox(
          width: 450,
          child: SingleChildScrollView(
            child: Column(
              children: [
                _formField(codeController, 'Material Code', 'Enter code'),
                const SizedBox(height: 12),
                _formField(nameController, 'Material Name', 'Enter name'),
                const SizedBox(height: 12),
                _formField(categoryController, 'Category', 'Example: Wood'),
                const SizedBox(height: 12),
                _formField(
                  dimensionsController,
                  'Dimensions / Size',
                  'Example: 8x4,  plywood thickness',
                ),
                const SizedBox(height: 12),
                _formField(
                  unitController,
                  'Unit',
                  'Example: Sheet, Kg, Sq.ft, CFT',
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryBlue,
              foregroundColor: AppColors.textWhite,
            ),
            onPressed: () async {
              if (codeController.text.trim().isEmpty ||
                  nameController.text.trim().isEmpty ||
                  unitController.text.trim().isEmpty) {
                _showMessage('Code, name and unit are required');
                return;
              }

              final payload = {
                'code': codeController.text.trim(),
                'name': nameController.text.trim(),
                'category': categoryController.text.trim(),
                'dimensions': dimensionsController.text.trim(),
                'unit': unitController.text.trim(),
              };

              try {
                if (material == null) {
                  await RawMaterialsApiService.instance.createMaterial(payload);
                } else {
                  await RawMaterialsApiService.instance.updateMaterial(
                    int.parse('${material['id']}'),
                    payload,
                  );
                }

                if (!dialogContext.mounted) return;
                Navigator.pop(dialogContext, true);
              } catch (e) {
                _showMessage(e.toString());
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    codeController.dispose();
    nameController.dispose();
    categoryController.dispose();
    dimensionsController.dispose();
    unitController.dispose();

    if (saved == true && mounted) {
      await _loadRawMaterials();
      _showMessage(
        material == null
            ? 'Raw material added successfully'
            : 'Raw material updated successfully',
      );
    }
  }

  Future<void> _showRawMaterialStockDialog({
    required bool isStockIn,
    required Map<String, dynamic> material,
  }) async {
    final quantityController = TextEditingController();
    final referenceController = TextEditingController();
    final remarksController = TextEditingController();

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: SizedBox(
          width: 550,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isStockIn ? 'Stock In Entry' : 'Stock Out Entry',
                  style: const TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text('${material['name']} (${material['code']})'),
                const SizedBox(height: 24),
                _formField(
                  quantityController,
                  'Quantity (${material['unit']})',
                  'Enter quantity',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                ),
                const SizedBox(height: 15),
                _formField(
                  referenceController,
                  'Reference Number',
                  'Enter reference number',
                ),
                const SizedBox(height: 15),
                _formField(
                  remarksController,
                  'Remarks',
                  'Reason or description',
                ),
                const SizedBox(height: 25),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(dialogContext, false),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () async {
                          final quantity = double.tryParse(
                            quantityController.text.trim(),
                          );

                          if (quantity == null || quantity <= 0) {
                            _showMessage('Enter a valid quantity');
                            return;
                          }

                          final notes = [
                            if (referenceController.text.trim().isNotEmpty)
                              'Reference: ${referenceController.text.trim()}',
                            if (remarksController.text.trim().isNotEmpty)
                              remarksController.text.trim(),
                          ].join(' - ');

                          try {
                            final materialId = int.parse('${material['id']}');

                            if (isStockIn) {
                              await RawMaterialsApiService.instance.addPurchase(
                                materialId,
                                {
                                  'quantity': quantity,
                                  'rate': 0,
                                  'invoiceNumber': referenceController.text
                                      .trim(),
                                  'purchaseDate': DateTime.now()
                                      .toIso8601String()
                                      .split('T')
                                      .first,
                                  'notes': notes,
                                },
                              );
                            } else {
                              await RawMaterialsApiService.instance.addUsage(
                                materialId,
                                {
                                  'quantity': quantity,
                                  'usageDate': DateTime.now()
                                      .toIso8601String()
                                      .split('T')
                                      .first,
                                  'purpose': remarksController.text.trim(),
                                  'notes': notes,
                                },
                              );
                            }

                            if (!dialogContext.mounted) return;
                            Navigator.pop(dialogContext, true);
                          } catch (e) {
                            _showMessage(e.toString());
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isStockIn
                              ? AppColors.success
                              : AppColors.woodBrown,
                          foregroundColor: AppColors.textWhite,
                        ),
                        child: Text(isStockIn ? 'Add Stock' : 'Remove Stock'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    quantityController.dispose();
    referenceController.dispose();
    remarksController.dispose();

    if (saved == true && mounted) {
      await _loadRawMaterials();
      _showMessage(
        isStockIn
            ? 'Raw material stock added successfully'
            : 'Raw material stock removed successfully',
      );
    }
  }

  Future<void> _showRawMaterialPurchaseDialog(
    Map<String, dynamic> material,
  ) async {
    final supplierController = TextEditingController();
    final invoiceController = TextEditingController();
    final quantityController = TextEditingController();
    final rateController = TextEditingController();
    final notesController = TextEditingController();
    final dateController = TextEditingController(
      text: DateTime.now().toIso8601String().split('T').first,
    );

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Add Purchase - ${material['name']}'),
        content: SizedBox(
          width: 450,
          child: SingleChildScrollView(
            child: Column(
              children: [
                _formField(
                  supplierController,
                  'Supplier Name',
                  'Enter supplier',
                ),
                const SizedBox(height: 12),
                _formField(
                  invoiceController,
                  'Invoice Number',
                  'Enter invoice number',
                ),
                const SizedBox(height: 12),
                _formField(dateController, 'Purchase Date', 'YYYY-MM-DD'),
                const SizedBox(height: 12),
                _formField(
                  quantityController,
                  'Quantity (${material['unit']})',
                  'Enter purchased quantity',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                ),
                const SizedBox(height: 12),
                _formField(
                  rateController,
                  'Rate per unit',
                  'Enter rate',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                ),
                const SizedBox(height: 12),
                _formField(notesController, 'Notes', 'Optional notes'),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryBlue,
              foregroundColor: AppColors.textWhite,
            ),
            onPressed: () async {
              final quantity = double.tryParse(quantityController.text.trim());
              final rate = rateController.text.trim().isEmpty
                  ? 0.0
                  : double.tryParse(rateController.text.trim());

              if (quantity == null ||
                  quantity <= 0 ||
                  rate == null ||
                  rate < 0) {
                _showMessage('Enter a valid quantity and rate');
                return;
              }

              try {
                await RawMaterialsApiService.instance.addPurchase(
                  int.parse('${material['id']}'),
                  {
                    'supplierName': supplierController.text.trim(),
                    'invoiceNumber': invoiceController.text.trim(),
                    'purchaseDate': dateController.text.trim(),
                    'quantity': quantity,
                    'rate': rate,
                    'notes': notesController.text.trim(),
                  },
                );

                if (!dialogContext.mounted) return;
                Navigator.pop(dialogContext, true);
              } catch (e) {
                _showMessage(e.toString());
              }
            },
            child: const Text('Save Purchase'),
          ),
        ],
      ),
    );

    supplierController.dispose();
    invoiceController.dispose();
    quantityController.dispose();
    rateController.dispose();
    notesController.dispose();
    dateController.dispose();

    if (saved == true && mounted) {
      await _loadRawMaterials();
      _showMessage('Material purchase saved successfully');
    }
  }

  Future<void> _showRawMaterialUsageDialog(
    Map<String, dynamic> material,
  ) async {
    final quantityController = TextEditingController();
    final purposeController = TextEditingController();
    final notesController = TextEditingController();
    final dateController = TextEditingController(
      text: DateTime.now().toIso8601String().split('T').first,
    );

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Record Usage - ${material['name']}'),
        content: SizedBox(
          width: 450,
          child: SingleChildScrollView(
            child: Column(
              children: [
                _formField(dateController, 'Usage Date', 'YYYY-MM-DD'),
                const SizedBox(height: 12),
                _formField(
                  quantityController,
                  'Used Quantity (${material['unit']})',
                  'Enter used quantity',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                ),
                const SizedBox(height: 12),
                _formField(purposeController, 'Purpose', 'Where was it used?'),
                const SizedBox(height: 12),
                _formField(notesController, 'Notes', 'Optional notes'),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryBlue,
              foregroundColor: AppColors.textWhite,
            ),
            onPressed: () async {
              final quantity = double.tryParse(quantityController.text.trim());

              if (quantity == null || quantity <= 0) {
                _showMessage('Enter a valid usage quantity');
                return;
              }

              try {
                await RawMaterialsApiService.instance.addUsage(
                  int.parse('${material['id']}'),
                  {
                    'usageDate': dateController.text.trim(),
                    'quantity': quantity,
                    'purpose': purposeController.text.trim(),
                    'notes': notesController.text.trim(),
                  },
                );

                if (!dialogContext.mounted) return;
                Navigator.pop(dialogContext, true);
              } catch (e) {
                _showMessage(e.toString());
              }
            },
            child: const Text('Save Usage'),
          ),
        ],
      ),
    );

    quantityController.dispose();
    purposeController.dispose();
    notesController.dispose();
    dateController.dispose();

    if (saved == true && mounted) {
      await _loadRawMaterials();
      _showMessage('Material usage saved successfully');
    }
  }

  Future<void> _showRawMaterialPurchaseForSelection() async {
    Map<String, dynamic>? selectedMaterial = rawMaterials.first;

    final material = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Select Raw Material'),
          content: DropdownButtonFormField<int>(
            initialValue: int.parse('${selectedMaterial!['id']}'),
            isExpanded: true,
            decoration: _formDecoration('Material'),
            items: rawMaterials.map((item) {
              return DropdownMenuItem<int>(
                value: int.parse('${item['id']}'),
                child: Text('${item['name']} (${item['unit']})'),
              );
            }).toList(),
            onChanged: (id) {
              if (id == null) return;
              setDialogState(() {
                selectedMaterial = rawMaterials.firstWhere(
                  (item) => int.parse('${item['id']}') == id,
                );
              });
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryBlue,
                foregroundColor: AppColors.textWhite,
              ),
              onPressed: () => Navigator.pop(dialogContext, selectedMaterial),
              child: const Text('Continue'),
            ),
          ],
        ),
      ),
    );

    if (material != null && mounted) {
      await _showRawMaterialPurchaseDialog(material);
    }
  }

  Widget _buildRawMaterials() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Raw Material Stock',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  onPressed: () => _showRawMaterialDialog(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    foregroundColor: AppColors.textWhite,
                  ),
                  icon: const Icon(Icons.add),
                  label: const Text('Add Material'),
                ),
                ElevatedButton.icon(
                  onPressed: rawMaterials.isEmpty
                      ? null
                      : _showRawMaterialPurchaseForSelection,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    foregroundColor: AppColors.textWhite,
                    disabledBackgroundColor: AppColors.border,
                    disabledForegroundColor: AppColors.textSecondary,
                  ),
                  icon: const Icon(Icons.add_shopping_cart),
                  label: const Text('Add Material Purchase'),
                ),
                IconButton(
                  onPressed: isRawMaterialsLoading ? null : _loadRawMaterials,
                  icon: const Icon(Icons.refresh),
                  tooltip: 'Refresh',
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (isRawMaterialsLoading)
          const Center(child: CircularProgressIndicator())
        else if (rawMaterialsError != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text(rawMaterialsError!),
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: _loadRawMaterials,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          )
        else if (rawMaterials.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: Text('No raw materials found. Add your first material.'),
              ),
            ),
          )
        else
          ...rawMaterials.map((material) {
            final purchased =
                double.tryParse('${material['totalPurchased']}') ?? 0;
            final used = double.tryParse('${material['totalUsed']}') ?? 0;
            final balance = double.tryParse('${material['balance']}') ?? 0;
            final unit = material['unit']?.toString() ?? '';

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      material['name']?.toString() ?? '',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Code: ${material['code'] ?? '-'}'
                      '  |  Category: ${material['category'] ?? '-'}',
                    ),
                    if ((material['dimensions'] ?? '').toString().isNotEmpty)
                      Text('Dimensions: ${material['dimensions']}'),
                    const Divider(height: 24),
                    Wrap(
                      spacing: 24,
                      runSpacing: 12,
                      children: [
                        _rawMaterialQuantity('Purchased', purchased, unit),
                        _rawMaterialQuantity('Used', used, unit),
                        _rawMaterialQuantity('Balance', balance, unit),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () =>
                              _showRawMaterialPurchaseDialog(material),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primaryBlue,
                            side: const BorderSide(
                              color: AppColors.primaryBlue,
                            ),
                            backgroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.add_shopping_cart),
                          label: const Text('Add Purchase'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () =>
                              _showRawMaterialUsageDialog(material),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primaryBlue,
                            side: const BorderSide(
                              color: AppColors.primaryBlue,
                            ),
                            backgroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.remove_circle_outline),
                          label: const Text('Record Usage'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () =>
                              _showRawMaterialDialog(material: material),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primaryBlue,
                            side: const BorderSide(
                              color: AppColors.primaryBlue,
                            ),
                            backgroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.edit),
                          label: const Text('Edit'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _rawMaterialQuantity(String label, double value, String unit) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.grey)),
        const SizedBox(height: 4),
        Text(
          '${value.toStringAsFixed(3)} $unit',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
  // =====================================================
  // OVERVIEW
  // =====================================================

  Widget _buildOverview() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 800) {
              return Column(
                children: [
                  _categorySummaryCard(),
                  const SizedBox(height: 16),
                  _lowStockCard(),
                ],
              );
            }

            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _categorySummaryCard()),
                const SizedBox(width: 16),
                Expanded(child: _lowStockCard()),
              ],
            );
          },
        ),
        const SizedBox(height: 24),
        _recentMovementsCard(),
      ],
    );
  }

  Widget _categorySummaryCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Inventory Categories',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 20),
          _categoryRow(
            'Finished Furniture',
            finishedGoodsCount,
            Icons.chair_outlined,
            AppColors.woodBrown,
          ),
          const SizedBox(height: 14),
          _categoryRow(
            'Raw Materials',
            rawMaterialsCount,
            Icons.forest_outlined,
            AppColors.success,
          ),
          const SizedBox(height: 14),
          _categoryRow(
            'Hardware',
            hardwareCount,
            Icons.build_outlined,
            AppColors.caramel,
          ),
          const SizedBox(height: 14),
          _categoryRow(
            'Accessories',
            accessoriesCount,
            Icons.handyman_outlined,
            AppColors.warning,
          ),
        ],
      ),
    );
  }

  Widget _categoryRow(String title, int count, IconData icon, Color color) {
    return Row(
      children: [
        Container(
          height: 42,
          width: 42,
          decoration: BoxDecoration(
            color: color.withOpacity(0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        Text(
          '$count items',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
      ],
    );
  }

  Widget _lowStockCard() {
    final lowItems = inventoryItems
        .where(
          (item) => item.quantity > 0 && item.quantity <= item.minimumStock,
        )
        .toList();

    final outItems = inventoryItems
        .where((item) => item.quantity == 0)
        .toList();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: AppColors.warning),
              SizedBox(width: 10),
              Text(
                'Stock Alerts',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 20),

          if (lowItems.isEmpty && outItems.isEmpty)
            const Text('No stock alerts')
          else
            ...lowItems.map((item) => _alertRow(item, false)),

          ...outItems.map((item) => _alertRow(item, true)),
        ],
      ),
    );
  }

  Widget _alertRow(InventoryItem item, bool isOut) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isOut
            ? AppColors.error.withOpacity(0.06)
            : AppColors.warning.withOpacity(0.06),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(
            isOut
                ? Icons.remove_shopping_cart_outlined
                : Icons.warning_amber_rounded,
            color: isOut ? AppColors.error : AppColors.warning,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  isOut
                      ? 'Out of stock'
                      : '${item.quantity} ${item.unit} remaining',
                  style: TextStyle(
                    fontSize: 12,
                    color: isOut ? AppColors.error : AppColors.warning,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () async {
              setState(() {
                selectedTab = 'Stock';
                selectedStockStatus = isOut ? 'Out of Stock' : 'Low Stock';
              });
            },
            child: const Text('View'),
          ),
        ],
      ),
    );
  }

  // =====================================================
  // STOCK LIST
  // =====================================================

  Widget _buildStockList() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFilters(),
        const SizedBox(height: 16),
        _buildInventoryTable(),
      ],
    );
  }

  Widget _buildFilters() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 650) {
            return Column(
              children: [
                _searchField(),
                const SizedBox(height: 12),
                _categoryFilter(),
                const SizedBox(height: 12),
                _statusFilter(),
              ],
            );
          }

          return Row(
            children: [
              Expanded(flex: 2, child: _searchField()),
              const SizedBox(width: 12),
              Expanded(child: _categoryFilter()),
              const SizedBox(width: 12),
              Expanded(child: _statusFilter()),
            ],
          );
        },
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
        hintText: 'Search stock...',
        prefixIcon: const Icon(Icons.search),
        filled: true,
        fillColor: AppColors.background,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  Widget _categoryFilter() {
    return DropdownButtonFormField<String>(
      value: selectedCategory,
      decoration: _filterDecoration('Category'),
      items: categories.map((category) {
        return DropdownMenuItem(value: category, child: Text(category));
      }).toList(),
      onChanged: (value) {
        setState(() {
          selectedCategory = value!;
        });
      },
    );
  }

  Widget _statusFilter() {
    return DropdownButtonFormField<String>(
      value: selectedStockStatus,
      decoration: _filterDecoration('Stock Status'),
      items: const [
        DropdownMenuItem(value: 'All', child: Text('All Status')),
        DropdownMenuItem(value: 'Available', child: Text('Available')),
        DropdownMenuItem(value: 'Low Stock', child: Text('Low Stock')),
        DropdownMenuItem(value: 'Out of Stock', child: Text('Out of Stock')),
      ],
      onChanged: (value) {
        setState(() {
          selectedStockStatus = value!;
        });
      },
    );
  }

  InputDecoration _filterDecoration(String label) {
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: AppColors.background,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    );
  }

  Widget _buildInventoryTable() {
    return Container(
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
                    'Stock Inventory',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                Text('${filteredItems.length} items'),
              ],
            ),
          ),
          const Divider(height: 1),

          if (filteredItems.isEmpty)
            const Padding(
              padding: EdgeInsets.all(35),
              child: Text('No inventory items found'),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < 700) {
                  return _mobileInventoryList();
                }

                return _desktopInventoryTable();
              },
            ),
        ],
      ),
    );
  }

  Widget _desktopInventoryTable() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,

      child: DataTable(
        columnSpacing: 22,
        headingRowColor: WidgetStateProperty.all(AppColors.background),
        columns: const [
          DataColumn(label: Text('Item')),
          DataColumn(label: Text('Category')),
          DataColumn(label: Text('Quantity')),
          DataColumn(label: Text('Min. Stock')),
          DataColumn(label: Text('Unit Price')),
          DataColumn(label: Text('Stock Value')),
          DataColumn(label: Text('Status')),
          DataColumn(label: Text('Actions')),
        ],
        rows: [
          ...filteredItems.map((item) {
            return DataRow(
              cells: [
                DataCell(
                  SizedBox(
                    width: 160,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          item.name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          item.code,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                DataCell(Text(item.type)),
                DataCell(Text('${item.quantity} ${item.unit}')),
                DataCell(Text('${item.minimumStock}')),
                DataCell(Text(_currency(item.unitPrice))),
                DataCell(Text(_currency(item.quantity * item.unitPrice))),
                DataCell(_stockBadge(item)),
                DataCell(_itemActions(item)),
              ],
            );
          }),
          ...rawMaterials
              .where((material) {
                final categoryMatch =
                    selectedCategory == 'All' ||
                    selectedCategory == 'Raw Materials';
                final name = '${material['name'] ?? ''}'.toLowerCase();
                final code = '${material['code'] ?? ''}'.toLowerCase();
                final searchMatch =
                    name.contains(searchQuery.toLowerCase()) ||
                    code.contains(searchQuery.toLowerCase());
                final balance = double.tryParse('${material['balance']}') ?? 0;
                final statusMatch =
                    selectedStockStatus == 'All' ||
                    (selectedStockStatus == 'Available' && balance > 0) ||
                    (selectedStockStatus == 'Out of Stock' && balance <= 0);
                return categoryMatch && searchMatch && statusMatch;
              })
              .map((material) {
                final balance = double.tryParse('${material['balance']}') ?? 0;
                final unit = material['unit']?.toString() ?? '';

                return DataRow(
                  cells: [
                    DataCell(
                      SizedBox(
                        width: 160,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text('${material['name'] ?? ''}'),
                            Text(
                              '${material['code'] ?? ''}',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const DataCell(Text('Raw Materials')),
                    DataCell(Text('$balance $unit')),
                    const DataCell(Text('-')),
                    const DataCell(Text('-')),
                    const DataCell(Text('-')),
                    DataCell(Text(balance > 0 ? 'Available' : 'Out of Stock')),
                    DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Stock In',
                            onPressed: () => _showRawMaterialStockDialog(
                              isStockIn: true,
                              material: material,
                            ),
                            icon: const Icon(
                              Icons.add_circle_outline,
                              color: AppColors.success,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Stock Out',
                            onPressed: () => _showRawMaterialStockDialog(
                              isStockIn: false,
                              material: material,
                            ),
                            icon: const Icon(
                              Icons.remove_circle_outline,
                              color: AppColors.error,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              }),
        ],
      ),
    );
  }

  Widget _mobileInventoryList() {
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: filteredItems.length,
      itemBuilder: (context, index) {
        final item = filteredItems[index];

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.border)),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 45,
                    height: 45,
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      item.type == 'Finished Furniture'
                          ? Icons.chair_outlined
                          : Icons.forest_outlined,
                      color: AppColors.woodBrown,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.name,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          item.code,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _stockBadge(item),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _mobileInfo(
                      'Quantity',
                      '${item.quantity} ${item.unit}',
                    ),
                  ),
                  Expanded(
                    child: _mobileInfo('Unit Price', _currency(item.unitPrice)),
                  ),
                  Expanded(
                    child: _mobileInfo(
                      'Stock Value',
                      _currency(item.quantity * item.unitPrice),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Text(
                    item.type,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  const Spacer(),
                  _itemActions(item),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _mobileInfo(String title, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 11),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
        ),
      ],
    );
  }

  Widget _stockBadge(InventoryItem item) {
    String status;
    Color color;

    if (item.quantity == 0) {
      status = 'Out of Stock';
      color = AppColors.error;
    } else if (item.quantity <= item.minimumStock) {
      status = 'Low Stock';
      color = AppColors.warning;
    } else {
      status = 'Available';
      color = AppColors.success;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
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

  Widget _itemActions(InventoryItem item) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Stock In',
          onPressed: () =>
              _showStockDialog(isStockIn: true, selectedItem: item),
          icon: const Icon(
            Icons.add_circle_outline,
            color: AppColors.success,
            size: 20,
          ),
        ),
        IconButton(
          tooltip: 'Stock Out',
          onPressed: () =>
              _showStockDialog(isStockIn: false, selectedItem: item),
          icon: const Icon(
            Icons.remove_circle_outline,
            color: AppColors.error,
            size: 20,
          ),
        ),
        IconButton(
          tooltip: 'Adjust Stock',
          onPressed: () => _showAdjustmentDialog(item),
          icon: const Icon(Icons.tune, color: AppColors.woodBrown, size: 20),
        ),
      ],
    );
  }

  // =====================================================
  // STOCK IN / OUT
  // =====================================================

  void _showStockDialog({
    required bool isStockIn,
    InventoryItem? selectedItem,
  }) {
    final quantityController = TextEditingController();
    final referenceController = TextEditingController();
    final remarksController = TextEditingController();

    InventoryItem? chosenItem;

    if (selectedItem != null) {
      for (final item in inventoryItems) {
        if (item.productId == selectedItem.productId) {
          chosenItem = item;
          break;
        }
      }
    }

    Set<int> selectedBusinessAccountIds = widget.businessAccounts
        .map((account) => account.id)
        .toSet();

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              child: SizedBox(
                width: 550,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isStockIn ? 'Stock In Entry' : 'Stock Out Entry',
                        style: const TextStyle(
                          fontSize: 23,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        isStockIn
                            ? 'Add stock to your inventory'
                            : 'Remove stock from your inventory',
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 24),

                      DropdownButtonFormField<InventoryItem>(
                        value: chosenItem,
                        decoration: _formDecoration('Select Item'),
                        items: inventoryItems
                            .fold<Map<int, InventoryItem>>({}, (map, item) {
                              map.putIfAbsent(item.productId, () => item);
                              return map;
                            })
                            .values
                            .map((item) {
                              return DropdownMenuItem<InventoryItem>(
                                value: item,
                                child: Text('${item.name} (${item.code})'),
                              );
                            })
                            .toList(),
                        onChanged: (value) {
                          setDialogState(() {
                            chosenItem = value;
                            selectedBusinessAccountIds = widget.businessAccounts
                                .map((account) => account.id)
                                .toSet();
                          });
                        },
                      ),

                      if (chosenItem != null) ...[
                        const SizedBox(height: 15),
                        const Text(
                          'Select Business Accounts',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 8),
                        ...widget.businessAccounts.map((account) {
                          final accountStock = inventoryItems.where(
                            (item) =>
                                item.productId == chosenItem!.productId &&
                                item.businessAccountId == account.id,
                          );

                          final currentQuantity = accountStock.isEmpty
                              ? 0
                              : accountStock.first.quantity;

                          return CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            value: selectedBusinessAccountIds.contains(
                              account.id,
                            ),
                            title: Text(account.name),
                            subtitle: Text(
                              'Stock: $currentQuantity ${chosenItem!.unit}',
                            ),
                            onChanged: (checked) {
                              setDialogState(() {
                                if (checked == true) {
                                  selectedBusinessAccountIds.add(account.id);
                                } else {
                                  selectedBusinessAccountIds.remove(account.id);
                                }
                              });
                            },
                          );
                        }),
                      ],

                      const SizedBox(height: 15),

                      _formField(
                        quantityController,
                        'Quantity',
                        'Enter quantity',
                        keyboardType: TextInputType.number,
                      ),

                      const SizedBox(height: 15),

                      _formField(
                        referenceController,
                        'Reference Number',
                        'PO / SO / Reference',
                      ),

                      const SizedBox(height: 15),

                      _formField(
                        remarksController,
                        'Remarks',
                        'Reason or description',
                      ),

                      const SizedBox(height: 25),

                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(dialogContext),
                              child: const Text('Cancel'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () async {
                                final quantity = int.tryParse(
                                  quantityController.text,
                                );

                                if (chosenItem == null ||
                                    quantity == null ||
                                    quantity <= 0) {
                                  _showMessage(
                                    'Select an item and enter a valid quantity',
                                  );
                                  return;
                                }

                                if (chosenItem!.productId <= 0) {
                                  _showMessage('Invalid Product ID');
                                  return;
                                }

                                if (selectedBusinessAccountIds.isEmpty) {
                                  _showMessage(
                                    'Select at least one Business Account',
                                  );
                                  return;
                                }

                                if (!isStockIn) {
                                  for (final accountId
                                      in selectedBusinessAccountIds) {
                                    final accountStock = inventoryItems.where(
                                      (item) =>
                                          item.productId ==
                                              chosenItem!.productId &&
                                          item.businessAccountId == accountId,
                                    );

                                    final availableQuantity =
                                        accountStock.isEmpty
                                        ? 0
                                        : accountStock.first.quantity;

                                    if (availableQuantity < quantity) {
                                      final accountName = widget
                                          .businessAccounts
                                          .firstWhere(
                                            (account) =>
                                                account.id == accountId,
                                          )
                                          .name;
                                      _showMessage(
                                        '$accountName has only $availableQuantity stock',
                                      );
                                      return;
                                    }
                                  }
                                }

                                try {
                                  final targetAccountIds =
                                      selectedBusinessAccountIds.toList();
                                  for (final accountId in targetAccountIds) {
                                    await InventoryApiService.instance
                                        .createMovement({
                                          'businessAccountId': accountId,
                                          'productId': chosenItem!.productId,
                                          'quantity': quantity,
                                          'direction': isStockIn ? 'in' : 'out',
                                          'notes':
                                              [
                                                    referenceController.text,
                                                    remarksController.text,
                                                  ]
                                                  .where(
                                                    (value) =>
                                                        value.trim().isNotEmpty,
                                                  )
                                                  .join(' - '),
                                        }, withoutBusinessAccountScope: true);
                                  }

                                  await _loadInventoryData();
                                  await _loadMovements();
                                  _notifyLowStockChanged();
                                } catch (e) {
                                  _showMessage('Stock update failed: $e');
                                  return;
                                }
                                Navigator.pop(dialogContext);

                                _showMessage(
                                  isStockIn
                                      ? 'Stock added successfully'
                                      : 'Stock removed successfully',
                                );
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: isStockIn
                                    ? AppColors.success
                                    : AppColors.woodBrown,
                                foregroundColor: Colors.white,
                              ),
                              child: Text(
                                isStockIn ? 'Add Stock' : 'Remove Stock',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  // =====================================================
  // STOCK ADJUSTMENT
  // =====================================================

  void _showAdjustmentDialog(InventoryItem item) {
    final quantityController = TextEditingController(
      text: item.quantity.toString(),
    );
    final remarksController = TextEditingController();

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Stock Adjustment'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(item.name),
              const SizedBox(height: 15),
              _formField(
                quantityController,
                'New Quantity',
                'Enter corrected quantity',
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 15),
              _formField(
                remarksController,
                'Adjustment Reason',
                'Reason for adjustment',
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final newQuantity = int.tryParse(quantityController.text);

                if (newQuantity == null || newQuantity < 0) {
                  _showMessage('Enter a valid quantity');
                  return;
                }

                final difference = newQuantity - item.quantity;

                if (difference != 0) {
                  try {
                    await InventoryApiService.instance.createMovement({
                      'businessAccountId': item.businessAccountId,
                      'productId': item.productId,
                      'quantity': difference.abs(),
                      'direction': difference > 0 ? 'in' : 'out',
                      'notes': 'Adjustment: ${remarksController.text}',
                    });

                    await _loadInventoryData();
                    await _loadMovements();
                    _notifyLowStockChanged();
                  } catch (e) {
                    _showMessage('Stock adjustment failed: $e');
                    return;
                  }
                }
                Navigator.pop(dialogContext);
                _showMessage('Stock adjusted successfully');
              },
              child: const Text('Save Adjustment'),
            ),
          ],
        );
      },
    );
  }

  // =====================================================
  // STOCK MOVEMENT LIST
  // =====================================================

  Widget _buildMovementList(String movementType) {
    final filtered = movements
        .where((movement) => movement.movementType == movementType)
        .toList();

    return _movementTable(filtered);
  }

  Widget _buildMovementHistory() {
    return _movementTable(movements);
  }

  Widget _movementTable(List<StockMovement> data) {
    return Container(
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
                    'Stock Movement History',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                Text('${data.length} records'),
              ],
            ),
          ),
          const Divider(height: 1),

          if (data.isEmpty)
            const Padding(
              padding: EdgeInsets.all(30),
              child: Text('No movement records'),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('Movement ID')),
                  DataColumn(label: Text('Product')),
                  DataColumn(label: Text('Type')),
                  DataColumn(label: Text('Quantity')),
                  DataColumn(label: Text('Date')),
                  DataColumn(label: Text('Branch')),
                  DataColumn(label: Text('Reference')),
                ],
                rows: data.map((movement) {
                  return DataRow(
                    cells: [
                      DataCell(Text(movement.movementId)),
                      DataCell(Text(movement.productName)),
                      DataCell(_movementBadge(movement.movementType)),
                      DataCell(
                        Text(
                          movement.movementType == 'Stock In'
                              ? '+${movement.quantity}'
                              : '-${movement.quantity}',
                        ),
                      ),
                      DataCell(Text(movement.date)),
                      DataCell(Text(movement.branch)),
                      DataCell(Text(movement.reference)),
                    ],
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _movementBadge(String type) {
    Color color;

    if (type == 'Stock In') {
      color = AppColors.success;
    } else if (type == 'Stock Out') {
      color = AppColors.error;
    } else {
      color = AppColors.warning;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        type,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  // =====================================================
  // RECENT MOVEMENTS
  // =====================================================

  Widget _recentMovementsCard() {
    final recent = movements.take(4).toList();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Recent Stock Movements',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 20),

          ...recent.map(
            (movement) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: movement.movementType == 'Stock In'
                          ? AppColors.success.withOpacity(0.12)
                          : AppColors.error.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      movement.movementType == 'Stock In'
                          ? Icons.add
                          : Icons.remove,
                      color: movement.movementType == 'Stock In'
                          ? AppColors.success
                          : AppColors.error,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          movement.productName,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          '${movement.movementType} • ${movement.date}',
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    movement.movementType == 'Stock In'
                        ? '+${movement.quantity}'
                        : '-${movement.quantity}',
                    style: TextStyle(
                      color: movement.movementType == 'Stock In'
                          ? AppColors.success
                          : AppColors.error,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================================
  // STOCK TRANSFERS
  // =====================================================

  Widget _buildTransferScreen() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Branch Stock Transfer',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'Transfer furniture or materials between branches',
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 25),

          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _transferSummary(
                'Pending Transfers',
                '3',
                Icons.pending_actions,
                AppColors.warning,
              ),
              _transferSummary(
                'Completed',
                '12',
                Icons.check_circle_outline,
                AppColors.success,
              ),
              _transferSummary(
                'In Transit',
                '2',
                Icons.local_shipping_outlined,
                AppColors.woodBrown,
              ),
            ],
          ),

          const SizedBox(height: 25),

          ElevatedButton.icon(
            onPressed: _showTransferDialog,
            icon: const Icon(Icons.swap_horiz),
            label: const Text('Create Transfer'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.woodBrown,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
            ),
          ),

          const SizedBox(height: 25),

          const Text(
            'Recent Transfers',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
          ),

          const SizedBox(height: 15),

          _transferRow(
            'TR-1001',
            'Main Branch',
            'Branch 2',
            'Dining Table',
            '2 Pieces',
            'Completed',
          ),
          _transferRow(
            'TR-1002',
            'Main Branch',
            'Branch 3',
            'Wooden Chair',
            '5 Pieces',
            'In Transit',
          ),
          _transferRow(
            'TR-1003',
            'Branch 2',
            'Main Branch',
            'Premium Sofa',
            '1 Piece',
            'Pending',
          ),
        ],
      ),
    );
  }

  Widget _transferSummary(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      width: 190,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 11)),
                const SizedBox(height: 5),
                Text(
                  value,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 20,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _transferRow(
    String id,
    String from,
    String to,
    String product,
    String quantity,
    String status,
  ) {
    return Container(
      padding: const EdgeInsets.all(15),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(id, style: const TextStyle(fontWeight: FontWeight.bold)),
              const Spacer(),
              _transferStatus(status),
            ],
          ),
          const SizedBox(height: 10),
          Text(product),
          const SizedBox(height: 5),
          Text(
            '$quantity • $from → $to',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _transferStatus(String status) {
    Color color;

    switch (status) {
      case 'Completed':
        color = AppColors.success;
        break;
      case 'In Transit':
        color = AppColors.woodBrown;
        break;
      default:
        color = AppColors.warning;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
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

  void _showTransferDialog() {
    final quantityController = TextEditingController();

    int? fromBusinessAccountId =
        selectedBusinessAccountId ??
        (widget.businessAccounts.isNotEmpty
            ? widget.businessAccounts.first.id
            : null);

    if (widget.businessAccounts.length < 2 || fromBusinessAccountId == null) {
      _showMessage('Transfer requires two Business Accounts');
      return;
    }

    int? toBusinessAccountId = widget.businessAccounts
        .firstWhere((account) => account.id != fromBusinessAccountId)
        .id;
    InventoryItem? selectedItem;
    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Create Stock Transfer'),
              content: SizedBox(
                width: 450,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<int>(
                      value: fromBusinessAccountId,
                      decoration: _formDecoration('From Business Account'),
                      items: widget.businessAccounts.map((account) {
                        return DropdownMenuItem<int>(
                          value: account.id,
                          child: Text(account.name),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setDialogState(() {
                          fromBusinessAccountId = value;
                          selectedItem = null;
                          toBusinessAccountId = null;
                        });
                      },
                    ),
                    const SizedBox(height: 15),
                    DropdownButtonFormField<InventoryItem>(
                      value: selectedItem,
                      decoration: _formDecoration('Select Item'),
                      items: inventoryItems
                          .where(
                            (item) =>
                                item.businessAccountId == fromBusinessAccountId,
                          )
                          .map((item) {
                            return DropdownMenuItem<InventoryItem>(
                              value: item,
                              child: Text(item.name),
                            );
                          })
                          .toList(),
                      onChanged: (value) {
                        setDialogState(() {
                          selectedItem = value;
                        });
                      },
                    ),
                    const SizedBox(height: 15),

                    DropdownButtonFormField<int>(
                      value: toBusinessAccountId,
                      decoration: _formDecoration('To Business Account'),
                      items: widget.businessAccounts
                          .where(
                            (account) => account.id != fromBusinessAccountId,
                          )
                          .map((account) {
                            return DropdownMenuItem<int>(
                              value: account.id,
                              child: Text(account.name),
                            );
                          })
                          .toList(),
                      onChanged: (value) {
                        setDialogState(() {
                          toBusinessAccountId = value;
                        });
                      },
                    ),
                    const SizedBox(height: 15),

                    _formField(
                      quantityController,
                      'Transfer Quantity',
                      'Enter quantity',
                      keyboardType: TextInputType.number,
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final quantity = int.tryParse(quantityController.text);

                    if (selectedItem == null ||
                        quantity == null ||
                        quantity <= 0 ||
                        fromBusinessAccountId == null ||
                        toBusinessAccountId == null ||
                        fromBusinessAccountId == toBusinessAccountId ||
                        selectedItem!.businessAccountId !=
                            fromBusinessAccountId) {
                      _showMessage(
                        'Check the selected item and transfer accounts',
                      );
                      return;
                    }

                    if (selectedItem!.quantity < quantity) {
                      _showMessage('Insufficient stock');
                      return;
                    }

                    try {
                      await InventoryApiService.instance.transferStock({
                        'fromBusinessAccountId': fromBusinessAccountId,
                        'toBusinessAccountId': toBusinessAccountId,
                        'productId': selectedItem!.productId,
                        'quantity': quantity,
                        'notes': 'Stock transfer',
                      });

                      await _loadInventoryData();
                      await _loadMovements();
                      _notifyLowStockChanged();

                      if (!mounted) return;

                      Navigator.pop(dialogContext);
                      _showMessage('Transfer created successfully');
                    } catch (e) {
                      _showMessage('Transfer failed: $e');
                    }
                  },
                  child: const Text('Create Transfer'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // =====================================================
  // FORM HELPERS
  // =====================================================

  Widget _formField(
    TextEditingController controller,
    String label,
    String hint, {
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      decoration: _formDecoration(label, hint: hint),
    );
  }

  InputDecoration _formDecoration(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: AppColors.background,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    );
  }

  // =====================================================
  // MESSAGES
  // =====================================================

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  // =====================================================
  // HELPERS
  // =====================================================

  String _currency(double value) {
    return '₹${value.toStringAsFixed(0)}';
  }
}
