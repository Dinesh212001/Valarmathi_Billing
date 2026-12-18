import '../core/network/api_client.dart';
import '../screens/quotations/quotations_screen.dart';
import '../screens/sales_orders/sales_orders_screen.dart';
import 'api_helpers.dart';
import 'sales_orders_service.dart';

/// Quotations  <->  /api/quotations
/// Creating / editing needs ONE account selected (not "Overall").
class QuotationsService {
  QuotationsService._();

  static final ApiClient _api = ApiClient.instance;

  // Backend: draft / issued / cancelled. Confirmed, Partially Paid and Paid are
  // all "issued"; Paid / Partially Paid are worked out from the recorded payments.
  static String _quotationStatusToApi(String value) {
    switch (value) {
      case 'Draft':
        return 'draft';
      case 'Cancelled':
        return 'cancelled';
      default:
        return 'issued';
    }
  }

  static String _quotationStatusFromApi(Map<String, dynamic> j) {
    switch (apiStr(j['status'])) {
      case 'draft':
        return 'Draft';
      case 'cancelled':
        return 'Cancelled';
      default:
        switch (apiStr(j['paymentStatus'])) {
          case 'paid':
            return 'Paid';
          case 'partial':
            return 'Partially Paid';
          default:
            return 'Confirmed';
        }
    }
  }

  static const Map<String, String> _methodLabels = {
    'cash': 'Cash',
    'upi': 'UPI',
    'card': 'Card',
    'bank_transfer': 'Bank Transfer',
    'cheque': 'Cheque',
  };

  static String _methodFromApi(String value) => _methodLabels[value] ?? 'Cash';

  static Quotation _quotationFromJson(
    Map<String, dynamic> j,
    Map<int, String> orderNos,
  ) {
    final gstEnabled = j['gstEnabled'] == true;
    final rawItems = apiRows(j['items']);

    var gstRate = 18.0;
    if (gstEnabled && rawItems.isNotEmpty) {
      final first = apiDouble(rawItems.first['gstRate']);
      if (first > 0) gstRate = first;
    }

    final lines = rawItems.map((e) {
      final quantity = apiInt(e['quantity'], 1);
      final rate = apiDouble(e['rate']);
      final discount = apiMoney(
        (quantity * rate - apiDouble(e['taxableValue']))
            .clamp(0, double.infinity)
            .toDouble(),
      );
      // Rows saved by this version keep Advance / Discount / Rent / own note
      // separately; older rows only have the combined discount.
      final split = e['lineDiscount'] != null;
      final advance = split ? apiDouble(e['lineAdvance']) : 0.0;
      final lineDiscount = split ? apiDouble(e['lineDiscount']) : discount;
      return QuotationLine(
        product: apiStr(e['product']),
        hsnSac: apiStr(e['hsnSac']),
        quantity: quantity,
        rate: rate,
        advance: advance,
        discount: lineDiscount,
        discountInput: lineDiscount == 0 ? '' : lineDiscount.toString(),
        rent: split ? apiDouble(e['lineRent']) : 0.0,
        empty: split ? apiStr(e['lineNote']) : '',
        colourName: apiStr(e['lineColor']),
      );
    }).toList();

    final salesOrderId = j['salesOrderId'] == null ? null : apiInt(j['salesOrderId']);
    final validUntil = ApiDates.toDayMonthYear(apiStr(j['validUntil']));

    final quotation = Quotation(
      quotationId: apiStr(j['quotationNo']),
      salesOrderNo: salesOrderId == null ? '' : (orderNos[salesOrderId] ?? ''),
      customer: apiStr(j['customerName']),
      branch: apiStr(j['accountName']),
      address: apiStr(j['customerAddress']),
      date: apiStr(j['quotationDate']),
      validUntil: validUntil.isEmpty ? 'Not specified' : validUntil,
      status: _quotationStatusFromApi(j),
      showPrices: apiStr(j['priceMode']) != 'without_price',
      includeGst: gstEnabled,
      gstRate: gstRate,
      additionalRent: (apiDouble(j['additionalRent']) -
              lines.fold<double>(0, (s, l) => s + l.rent))
          .clamp(0, double.infinity)
          .toDouble(),
      createdByName: apiStr(j['createdBy']),
      items: lines,
    );
    quotation.id = apiInt(j['id']);
    quotation.bankAccountId = apiStr(j['bankAccountId']);
    quotation.amountPaid = apiDouble(j['paidAmount']);
    quotation.paymentMethod = _methodFromApi(apiStr(j['paymentMethod']));
    return quotation;
  }

  static Future<List<Quotation>> fetchAll(List<SalesOrder> orders) async {
    final rows = await apiLoadAll('/quotations');
    final orderNos = SalesOrdersService.orderNoById(orders);
    return rows.map((r) => _quotationFromJson(r, orderNos)).toList();
  }

  /// The backend has no per-line "advance" or "rent". To keep the totals the
  /// same, line advance is added to the line discount and line rent is added
  /// to the quotation's additional rent.
  static Future<Quotation> save(
    Quotation q,
    List<SalesOrder> orders,
  ) async {
    final lineRent = q.items.fold<double>(0, (sum, e) => sum + e.rent);

    final body = <String, dynamic>{
      // New quotation: saved in the account of its Sales Order (works from Overall too).
      if (q.id == null && q.accountId != null) 'businessAccountId': q.accountId,
      'bankAccountId': q.bankAccountId.isEmpty ? null : q.bankAccountId,
      'amountPaid': q.amountPaid,
      'paymentMethod': q.paymentMethod,
      'customerName': q.customer,
      'customerAddress': q.address,
      'salesOrderId': SalesOrdersService.idForOrderNo(orders, q.salesOrderNo),
      'quotationDate': ApiDates.toIso(q.date),
      'validUntil': ApiDates.toIso(q.validUntil),
      'status': _quotationStatusToApi(q.status),
      'showPrices': q.showPrices,
      'includeGst': q.includeGst,
      'gstRate': q.gstRate,
      'additionalRent': q.additionalRent + lineRent,
      'items': q.items
          .map(
            (e) => {
              'product': e.product,
              'hsnSac': e.hsnSac,
              'quantity': e.quantity,
              'rate': e.rate,
              'discount': e.discount + e.advance,
              'lineAdvance': e.advance,
              'lineRent': e.rent,
              'lineNote': e.empty,
              'lineColor': e.colourName,
            },
          )
          .toList(),
    };

    final data = q.id == null
        ? await _api.post('/quotations', body)
        : await _api.put('/quotations/${q.id}', body);
    return _quotationFromJson(apiMap(data), SalesOrdersService.orderNoById(orders));
  }

  static Future<void> delete(Quotation q) async {
    if (q.id == null) return;
    await _api.delete('/quotations/${q.id}');
  }
}
