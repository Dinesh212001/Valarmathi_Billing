import '../core/network/api_client.dart';
import '../screens/sales_orders/sales_orders_screen.dart';
import 'api_helpers.dart';

/// Sales Orders  <->  /api/sales-orders
/// Creating / editing needs ONE account selected (not "Overall").
class SalesOrdersService {
  SalesOrdersService._();

  static final ApiClient _api = ApiClient.instance;

  static const Map<String, String> _orderStatusToApi = {
    'New': 'new',
    'Confirmed': 'confirmed',
    'Production': 'production',
    'Quality Check': 'quality_check',
    'Ready for Delivery': 'ready_for_delivery',
    'Delivered': 'delivered',
    'Cancelled': 'cancelled',
  };

  static String _orderStatusFromApi(String value) {
    for (final e in _orderStatusToApi.entries) {
      if (e.value == value) return e.key;
    }
    switch (value) {
      case 'quoted':
        return 'Confirmed';
      case 'invoiced':
        return 'Delivered';
      default:
        return 'New'; // 'open' and anything unknown
    }
  }

  static SalesOrder _orderFromJson(Map<String, dynamic> j) {
    final order = SalesOrder(
      orderId: apiStr(j['orderNo']),
      customer: apiStr(j['customerName']),
      branch: apiStr(j['accountName']),
      accountId: apiInt(j['businessAccountId']) == 0
          ? null
          : apiInt(j['businessAccountId']),
      orderDate: ApiDates.toDmy(apiStr(j['orderDate'])),
      deliveryDate: ApiDates.toDmy(apiStr(j['deliveryDate'])),
      address: apiStr(j['customerAddress']),
      status: _orderStatusFromApi(apiStr(j['status'])),
      notes: apiStr(j['notes']),
      createdByName: apiStr(j['createdBy']),
      items: apiRows(j['items'])
          .map(
            (e) => OrderItem(
              product: apiStr(e['description']),
              hsn: apiStr(e['hsnCode']),
              quantity: apiInt(e['quantity'], 1),
              rate: apiDouble(e['rate']),
            ),
          )
          .toList(),
    );
    order.id = apiInt(j['id']);
    return order;
  }

  static Future<List<SalesOrder>> fetchAll() async {
    final rows = await apiLoadAll('/sales-orders');
    return rows.map(_orderFromJson).toList();
  }

  /// Creates (id == null) or updates a Sales Order. Returns the saved record
  /// with the number given by the server.
  static Future<SalesOrder> save(SalesOrder order) async {
    final orderDate = ApiDates.toIso(order.orderDate);

    final body = <String, dynamic>{
      // New order: saved in the account chosen in the form (works from Overall too).
      if (order.id == null && order.accountId != null)
        'businessAccountId': order.accountId,
      'customerName': order.customer,
      'customerAddress': order.address,
      if (orderDate != null) 'orderDate': orderDate,
      'deliveryDate': ApiDates.toIso(order.deliveryDate),
      'status': _orderStatusToApi[order.status] ?? 'new',
      'notes': order.notes,
      'items': order.items
          .map(
            (e) => {
              'description': e.product,
              'hsnCode': e.hsn,
              'quantity': e.quantity,
              'rate': e.rate,
              'gstRate': 0,
            },
          )
          .toList(),
    };

    final data = order.id == null
        ? await _api.post('/sales-orders', body)
        : await _api.put('/sales-orders/${order.id}', body);
    return _orderFromJson(apiMap(data));
  }

  static Future<void> delete(SalesOrder order) async {
    if (order.id == null) return;
    await _api.delete('/sales-orders/${order.id}');
  }

  /// id -> order number (used by Quotations and Invoices to show "SO-001").
  static Map<int, String> orderNoById(List<SalesOrder> orders) => {
        for (final o in orders)
          if (o.id != null) o.id!: o.orderId,
      };

  /// order number -> backend id (used when saving a Quotation / Invoice).
  static int? idForOrderNo(List<SalesOrder> orders, String orderNo) {
    for (final o in orders) {
      if (o.orderId == orderNo) return o.id;
    }
    return null;
  }
}
