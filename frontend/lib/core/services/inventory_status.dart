import 'package:flutter/foundation.dart';

import '../../services/inventory/inventory_api_service.dart';

class InventoryStatus {
  static final ValueNotifier<bool> hasOutOfStock =
      ValueNotifier<bool>(false);

  static final ValueNotifier<int> outOfStockCount =
      ValueNotifier<int>(0);

  static bool _isLoading = false;
  static bool _hasLoaded = false;

  static Future<void> load({bool refresh = false}) async {
    if (_isLoading || (_hasLoaded && !refresh)) return;

    _isLoading = true;

    try {
      final items =
          await InventoryApiService.instance.fetchInventory();

      final outOfStockProductIds = items
    .where((item) {
      final quantity = num.tryParse(
        item['quantity']?.toString() ?? '',
      );
      return quantity == 0;
    })
    .map((item) => int.tryParse(item['productId']?.toString() ?? ''))
    .whereType<int>()
    .toSet();

final count = outOfStockProductIds.length;
      outOfStockCount.value = count;
      hasOutOfStock.value = count > 0;
      _hasLoaded = true;
    } catch (_) {
      // Keep existing status.
    } finally {
      _isLoading = false;
    }
  }
}