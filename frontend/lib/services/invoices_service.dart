import '../core/network/api_client.dart';
import '../screens/invoices/invoices_screen.dart';
import '../screens/sales_orders/sales_orders_screen.dart';
import 'api_helpers.dart';
import 'sales_orders_service.dart';

/// Invoices  <->  /api/invoices
/// Creating / editing needs ONE account selected (not "Overall").
class InvoicesService {
  InvoicesService._();

  static final ApiClient _api = ApiClient.instance;

  // The backend only knows draft / issued / cancelled for invoices.
  // Paid / Partially Paid come from the payments recorded for the invoice
  // (amount paid), so those statuses are saved as "issued".
  static String _invoiceStatusToApi(String value) {
    switch (value) {
      case 'Draft':
        return 'draft';
      case 'Cancelled':
        return 'cancelled';
      default:
        return 'issued';
    }
  }

  static String _invoiceStatusFromApi(String value) {
    switch (value) {
      case 'draft':
        return 'Draft';
      case 'cancelled':
        return 'Cancelled';
      default:
        return 'Confirmed';
    }
  }

  static const Map<String, String> _methodLabels = {
    'cash': 'Cash',
    'upi': 'UPI',
    'card': 'Card',
    'bank_transfer': 'Bank Transfer',
    'cheque': 'Cheque',
  };

  /// Paid / Partially Paid come from the Payments (paymentStatus), not from a status the user types.
  static String _statusFromApi(Map<String, dynamic> j) {
    final base = _invoiceStatusFromApi(apiStr(j['status']));
    if (base != 'Confirmed') return base;
    switch (apiStr(j['paymentStatus'])) {
      case 'paid':
        return 'Paid';
      case 'partial':
        return 'Partially Paid';
      default:
        return 'Confirmed';
    }
  }

  static InvoiceRecord _invoiceFromJson(
    Map<String, dynamic> j,
    Map<int, String> orderNos,
  ) {
    final salesOrderId = j['salesOrderId'] == null ? null : apiInt(j['salesOrderId']);

    final invoice = InvoiceRecord(
      invoiceNo: apiStr(j['invoiceNo']),
      salesOrderNo: salesOrderId == null ? '' : (orderNos[salesOrderId] ?? ''),
      customer: apiStr(j['customerName']),
      branch: apiStr(j['accountName']),
      customerGstin: apiStr(j['customerGstin']),
      billingAddress: apiStr(j['billingAddress']),
      shippingAddress: '', // not stored by the backend yet
      invoiceDate: apiStr(j['invoiceDate']),
      dueDate: '', // not stored by the backend yet
      status: _statusFromApi(j),
      additionalRent: apiDouble(j['additionalRent']),
      earlierAdvance: apiDouble(j['earlierAdvance']),
      // Money received against this invoice (rows of the Payments page).
      paymentAmount: apiDouble(j['paidAmount']),
      paymentDate: '',
      paymentMethod: _methodLabels[apiStr(j['paymentMethod'])] ?? '',
      paymentAccount: '',
      paymentNote: '',
      items: apiRows(j['items']).map((e) {
        final quantity = apiInt(e['quantity'], 1);
        final rate = apiDouble(e['rate']);
        final combined = apiMoney(
          (quantity * rate - apiDouble(e['taxableValue']))
              .clamp(0, double.infinity)
              .toDouble(),
        );
        // New rows keep Advance / Discount / Rent / own note separately.
        final split = e['lineDiscount'] != null;
        return InvoiceLine(
          product: apiStr(e['product']),
          hsnSac: apiStr(e['hsnSac']),
          quantity: quantity,
          rate: rate,
          discount: split ? apiDouble(e['lineDiscount']) : combined,
          advance: split ? apiDouble(e['lineAdvance']) : 0.0,
          rent: split ? apiDouble(e['lineRent']) : 0.0,
          color: apiStr(e['lineColor']),
          empty: split ? apiStr(e['lineNote']) : '',
          gstRate: apiDouble(e['gstRate'], 18),
        );
      }).toList(),
    );
    // Product rent is saved inside the invoice's additional rent; take it out again.
    invoice.additionalRent = (invoice.additionalRent - invoice.lineRent)
        .clamp(0, double.infinity)
        .toDouble();
    invoice.id = apiInt(j['id']);
    invoice.bankAccountId = apiStr(j['bankAccountId']);
    invoice.delivered = j['deliveredAt'] != null;
    return invoice;
  }

  static Future<List<InvoiceRecord>> fetchAll(List<SalesOrder> orders) async {
    final rows = await apiLoadAll('/invoices');
    final orderNos = SalesOrdersService.orderNoById(orders);
    return rows.map((r) => _invoiceFromJson(r, orderNos)).toList();
  }

  static Future<InvoiceRecord> save(
    InvoiceRecord inv,
    List<SalesOrder> orders,
  ) async {
    final body = <String, dynamic>{
      // New invoice: saved in the account of its Sales Order (works from Overall too).
      if (inv.id == null && inv.accountId != null) 'businessAccountId': inv.accountId,
      'bankAccountId': inv.bankAccountId.isEmpty ? null : inv.bankAccountId,
      'amountPaid': inv.paymentAmount,
      'paymentMethod': inv.paymentMethod,
      if (ApiDates.toIso(inv.paymentDate) != null)
        'paymentDate': ApiDates.toIso(inv.paymentDate),
      'customerName': inv.customer,
      'customerAddress': inv.billingAddress,
      'customerGstin': inv.customerGstin,
      'salesOrderId': SalesOrdersService.idForOrderNo(orders, inv.salesOrderNo),
      'invoiceDate': ApiDates.toIso(inv.invoiceDate),
      'supplyType': 'intra_state',
      'status': _invoiceStatusToApi(inv.status),
      // Line rent is saved together with the invoice's additional rent.
      'additionalRent': inv.additionalRent + inv.lineRent,
      'earlierAdvance': inv.earlierAdvance,
      'items': inv.items
          .map(
            (e) => {
              'product': e.product,
              'hsnSac': e.hsnSac,
              'quantity': e.quantity,
              'rate': e.rate,
              // Line advance is saved as part of the line discount.
              'discount': e.discount + e.advance,
              'lineAdvance': e.advance,
              'lineRent': e.rent,
              'lineColor': e.color,
              'lineNote': e.empty,
              'gstRate': e.gstRate,
            },
          )
          .toList(),
    };

    final data = inv.id == null
        ? await _api.post('/invoices', body)
        : await _api.put('/invoices/${inv.id}', body);
    return _invoiceFromJson(apiMap(data), SalesOrdersService.orderNoById(orders));
  }

  /// "Mark Delivered": the products go out of the stock of the invoice's account.
  /// delivered = false brings the stock back.
  static Future<void> setDelivered(InvoiceRecord inv, {required bool delivered}) async {
    if (inv.id == null) return;
    await _api.post('/invoices/${inv.id}/${delivered ? 'deliver' : 'undeliver'}', {});
  }

  static Future<void> delete(InvoiceRecord inv) async {
    if (inv.id == null) return;
    await _api.delete('/invoices/${inv.id}');
  }
}
