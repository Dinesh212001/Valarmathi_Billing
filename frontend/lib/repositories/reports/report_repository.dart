// Data source for the Reports module (pure Dart).
//
// The screens only talk to ReportRepository. When the backend is ready,
// write an ApiReportRepository that fills a ReportDataSet from the API and
// pass it to ReportsScreen(repository: ...). Nothing else needs to change.
import '../../models/reports/report_models.dart';

abstract class ReportRepository {
  /// True while the data is demo data (a banner is shown in the UI).
  bool get isSample;

  /// Records for the selected branch and date range.
  Future<ReportDataSet> load(ReportQuery query);
}

class _Sale {
  final String no;
  final int ago;
  final String cust, type, branch, category, product, colour, hsn;
  final double taxable, rent, paidFrac;
  final bool cancelled;
  const _Sale(
    this.no,
    this.ago,
    this.cust,
    this.type,
    this.branch,
    this.taxable,
    this.rent,
    this.paidFrac,
    this.category,
    this.product,
    this.colour,
    this.hsn, {
    this.cancelled = false,
  });

  double get rate => 18; // sample GST rate
}

/// Demo data until the backend exists. Production data is only generated when
/// includeProduction is true (the production module does not exist yet).
class SampleReportRepository implements ReportRepository {
  SampleReportRepository({
    this.includeProduction = false,
    this.branches = const [
      'Salem Branch',
      'Chennai Branch',
      'Coimbatore Branch',
    ],
  });

  final bool includeProduction;

  /// Branch names of the app, so demo data uses your real branch names.
  final List<String> branches;
  ReportDataSet? _cache;

  @override
  bool get isSample => true;

  @override
  Future<ReportDataSet> load(ReportQuery query) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    _cache ??= _build();
    return _cache!.filtered(query);
  }

  static DateTime _d(int ago) {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day - ago);
  }

  static DateTime _t(int ago, int h, int m) {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day - ago, h, m);
  }

  ReportDataSet _build() {
    String pick(int i) =>
        branches.isEmpty ? 'Main Branch' : branches[i % branches.length];
    final salem = pick(0), chennai = pick(1), cbe = pick(2);
    final branchList = <String>[salem, chennai, cbe];

    final sales = <_Sale>[
      _Sale(
        'F/130',
        1,
        'Sri Kumaran Store',
        'Dealer',
        salem,
        2000,
        100,
        0,
        'Chair',
        'Chair 001',
        'Walnut Brown',
        '94036000',
      ),
      _Sale(
        'F/129',
        2,
        'Arun Kumar',
        'Customer',
        salem,
        45001,
        0,
        1,
        'Sofa',
        'Teak Sofa 3 Seater',
        'Walnut Brown',
        '94016100',
      ),
      _Sale(
        'F/128',
        5,
        'Sri Lakshmi Furniture',
        'Dealer',
        chennai,
        70000,
        500,
        0.4,
        'Wardrobe',
        'Wardrobe 4 Door',
        'Natural Teak',
        '94036000',
      ),
      _Sale(
        'F/127',
        9,
        'Priya',
        'Customer',
        cbe,
        72000,
        300,
        1,
        'Bed',
        'Queen Size Bed',
        'Cream',
        '94035001',
      ),
      _Sale(
        'F/126',
        14,
        'Ramesh',
        'Customer',
        chennai,
        38500,
        0,
        0,
        'Table',
        'Dining Table 6 Seater',
        'Natural Teak',
        '94036000',
      ),
      _Sale(
        'F/125',
        20,
        'Lakshmi Traders',
        'Dealer',
        cbe,
        12000,
        100,
        1,
        'Chair',
        'Office Chair',
        'Black',
        '94013000',
      ),
      _Sale(
        'F/124',
        35,
        'Kumar Stores',
        'Dealer',
        salem,
        26000,
        200,
        0.5,
        'Table',
        'Coffee Table Set',
        'Walnut Brown',
        '94036000',
      ),
      _Sale(
        'F/123',
        6,
        'Kumar Stores',
        'Dealer',
        salem,
        15001,
        0,
        0,
        'Sofa',
        'Teak Sofa 2 Seater',
        'Cream',
        '94016100',
        cancelled: true,
      ),
    ];

    final invoices = <InvoiceRec>[];
    final lines = <InvoiceLine>[];
    final payments = <PaymentRec>[];
    const methods = ['UPI', 'Cash', 'Bank Transfer', 'Cheque', 'Card'];
    var mi = 0;
    for (final s in sales) {
      final cgst = s.taxable * s.rate / 200;
      final total = s.taxable + cgst * 2 + s.rent;
      final paid = s.cancelled ? 0.0 : total * s.paidFrac;
      final status = s.cancelled
          ? 'Cancelled'
          : (s.paidFrac >= 1
                ? 'Paid'
                : (s.paidFrac <= 0 ? 'Pending' : 'Partial'));
      invoices.add(
        InvoiceRec(
          no: s.no,
          date: _d(s.ago),
          branch: s.branch,
          customer: s.cust,
          customerType: s.type,
          taxable: s.taxable,
          cgst: cgst,
          sgst: cgst,
          igst: 0,
          autoRent: s.rent,
          total: total,
          paid: paid,
          status: status,
          cancelledBy: s.cancelled ? 'Billing Staff' : '',
          cancelReason: s.cancelled ? 'Wrong item selected' : '',
        ),
      );
      lines.add(
        InvoiceLine(
          s.no,
          _d(s.ago),
          s.branch,
          s.product,
          s.category,
          s.colour,
          s.hsn,
          s.rate,
          1 + s.ago % 3,
          s.taxable,
          false,
        ),
      );
      if (paid > 0) {
        final m = methods[mi % methods.length];
        mi++;
        payments.add(
          PaymentRec(
            'RCPT-${s.no.replaceAll('/', '-')}',
            _d(s.ago > 0 ? s.ago - 1 : 0),
            s.branch,
            s.no,
            s.cust,
            m,
            paid,
            m == 'Cash' ? '-' : '$m-${4500 + mi * 37}',
          ),
        );
      }
    }

    final purchases = <PurchaseRec>[
      PurchaseRec(
        'P-001',
        _d(3),
        salem,
        'Tamil Nadu Timber Suppliers',
        60000,
        10800,
        70800,
        70800,
      ),
      PurchaseRec(
        'P-002',
        _d(8),
        chennai,
        'Sri Hardware Traders',
        18000,
        3240,
        21240,
        10000,
      ),
      PurchaseRec(
        'P-003',
        _d(16),
        cbe,
        'Tamil Nadu Timber Suppliers',
        42000,
        7560,
        49560,
        0,
      ),
      PurchaseRec(
        'P-004',
        _d(30),
        salem,
        'Foam and Fabric House',
        15001,
        2700,
        17700,
        17700,
      ),
    ];

    final advances = <AdvanceRec>[
      AdvanceRec('SO-001', _d(1), salem, 'Sri Kumaran Store', 4600, 500, 0),
      AdvanceRec('SO-002', _d(4), salem, 'Arun Kumar', 72000, 30000, 30000),
      AdvanceRec(
        'SO-003',
        _d(8),
        chennai,
        'Sri Lakshmi Furniture',
        95001,
        40000,
        0,
      ),
    ];

    final orders = <OrderRec>[
      OrderRec('SO-001', _d(2), salem, 'Sri Kumaran Store', 'Quotation', 4600),
      OrderRec('SO-002', _d(6), salem, 'Arun Kumar', 'Invoice', 72000),
      OrderRec(
        'SO-003',
        _d(9),
        chennai,
        'Sri Lakshmi Furniture',
        'Delivered',
        95001,
      ),
      OrderRec('SO-004', _d(3), cbe, 'Priya', 'Sales Order', 38500),
    ];

    const raw = [
      ['Teak Wood', 'cft', '40', '20'],
      ['Plywood Sheet', 'sheet', '60', '25'],
      ['Foam Sheet', 'sheet', '30', '10'],
      ['Wood Polish', 'litre', '25', '10'],
      ['Screws', 'box', '50', '15'],
      ['Hinges', 'pcs', '200', '80'],
    ];
    const fin = [
      ['Sofa', 'pcs', '12', '4'],
      ['Chair', 'pcs', '30', '10'],
      ['Dining Table', 'pcs', '9', '3'],
      ['Wardrobe', 'pcs', '6', '2'],
      ['Bed', 'pcs', '8', '3'],
    ];
    final stock = <StockRec>[];
    final movements = <MovementRec>[];
    for (var bi = 0; bi < branchList.length; bi++) {
      for (final group in [raw, fin]) {
        final kind = identical(group, raw) ? 'Raw Material' : 'Finished Goods';
        for (var pi = 0; pi < group.length; pi++) {
          final g = group[pi];
          final opening = double.parse(g[2]) - bi * 2;
          final inQ = 6.0 + bi + pi;
          final outQ = opening * 0.5 + pi * 2 + bi * 3;
          final minL = double.parse(g[3]);
          stock.add(
            StockRec(
              g[0],
              kind,
              g[1],
              branchList[bi],
              opening,
              inQ,
              outQ,
              minL,
            ),
          );
          movements.add(
            MovementRec(
              _d(12 - pi),
              branchList[bi],
              g[0],
              kind,
              'IN',
              inQ,
              'PUR-P-00${1 + bi}',
            ),
          );
          movements.add(
            MovementRec(
              _d(4 + pi),
              branchList[bi],
              g[0],
              kind,
              'OUT',
              outQ,
              kind == 'Raw Material' ? 'Production' : 'Invoice',
            ),
          );
        }
      }
    }

    final transfers = <TransferRec>[
      TransferRec(_d(5), salem, chennai, 'Sofa', 2, 'Received'),
      TransferRec(_d(10), cbe, salem, 'Plywood Sheet', 15, 'Received'),
      TransferRec(_d(1), chennai, cbe, 'Teak Wood', 8, 'In Transit'),
    ];

    final returns = <ReturnRec>[
      ReturnRec(
        'SR-001',
        _d(4),
        chennai,
        'Sales',
        'F/128',
        'Sri Lakshmi Furniture',
        5900,
      ),
      ReturnRec(
        'SR-002',
        _d(11),
        salem,
        'Sales',
        'F/124',
        'Kumar Stores',
        12000,
      ),
      ReturnRec(
        'PR-001',
        _d(7),
        chennai,
        'Purchase',
        'P-002',
        'Sri Hardware Traders',
        3540,
      ),
    ];

    final audit = <AuditRec>[
      AuditRec(
        _t(1, 10, 15),
        'Admin',
        'Owner',
        'Created Invoice',
        'F/130',
        salem,
      ),
      AuditRec(
        _t(1, 11, 5),
        'Billing Staff 1',
        'Billing Staff',
        'Recorded Payment',
        'RCPT-F-129',
        salem,
      ),
      AuditRec(
        _t(2, 15, 40),
        'Admin',
        'Owner',
        'Edited Product',
        'Teak Sofa 3 Seater',
        salem,
      ),
      AuditRec(
        _t(6, 12, 20),
        'Billing Staff 1',
        'Billing Staff',
        'Cancelled Invoice',
        'F/123',
        salem,
      ),
      AuditRec(
        _t(5, 9, 30),
        'Manager Chennai',
        'Branch Manager',
        'Created Sales Return',
        'SR-001',
        chennai,
      ),
      AuditRec(
        _t(7, 16, 0),
        'Manager Chennai',
        'Branch Manager',
        'Created Purchase Return',
        'PR-001',
        chennai,
      ),
      AuditRec(
        _t(3, 14, 10),
        'Billing Staff 2',
        'Billing Staff',
        'Created Sales Order',
        'SO-004',
        cbe,
      ),
    ];

    final customers = <CustomerRec>[
      CustomerRec(
        'Sri Kumaran Store',
        'Dealer',
        'Dharmapuri, Tamil Nadu',
        '9865001001',
        'kumaran@example.com',
        'Selvakumar',
        '33XXXXXXXXXXXXX',
        salem,
      ),
      CustomerRec(
        'Sri Lakshmi Furniture',
        'Dealer',
        'Chennai, Tamil Nadu',
        '9865001002',
        'lakshmi@example.com',
        'Manager',
        '33XXXXXXXXXXXXX',
        chennai,
      ),
      CustomerRec(
        'Lakshmi Traders',
        'Dealer',
        'Coimbatore, Tamil Nadu',
        '9865001003',
        'traders@example.com',
        'Owner',
        '33XXXXXXXXXXXXX',
        cbe,
      ),
      CustomerRec(
        'Arun Kumar',
        'Customer',
        'Salem, Tamil Nadu',
        '9876543210',
        'arun@example.com',
        '-',
        '-',
        salem,
      ),
      CustomerRec(
        'Priya',
        'Customer',
        'Coimbatore, Tamil Nadu',
        '9876543211',
        'priya@example.com',
        '-',
        '-',
        cbe,
      ),
      CustomerRec(
        'Ramesh',
        'Customer',
        'Chennai, Tamil Nadu',
        '9876543212',
        'ramesh@example.com',
        '-',
        '-',
        chennai,
      ),
    ];

    List<ProductionRec>? production;
    if (includeProduction) {
      production = <ProductionRec>[
        ProductionRec(
          'PRD-001',
          _d(10),
          salem,
          'Sofa',
          5,
          5,
          'Completed',
          const [
            MaterialUse('Teak Wood', 'cft', 30, 32, 2),
            MaterialUse('Foam Sheet', 'sheet', 10, 10, 0),
          ],
        ),
        ProductionRec(
          'PRD-002',
          _d(6),
          chennai,
          'Wardrobe',
          4,
          2,
          'In Progress',
          const [MaterialUse('Plywood Sheet', 'sheet', 20, 11, 1)],
        ),
        ProductionRec(
          'PRD-003',
          _d(2),
          cbe,
          'Dining Table',
          6,
          0,
          'Pending',
          const [],
        ),
      ];
    }

    return ReportDataSet(
      customers: customers,
      invoices: invoices,
      lines: lines,
      payments: payments,
      purchases: purchases,
      advances: advances,
      orders: orders,
      stock: stock,
      movements: movements,
      transfers: transfers,
      returns: returns,
      audit: audit,
      production: production,
    );
  }
}
