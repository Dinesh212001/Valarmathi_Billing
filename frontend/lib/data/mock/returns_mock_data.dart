import '../../models/returns/return_enums.dart';
import '../../models/returns/return_source_document.dart';

/// Immutable branch reference entry used across mock ERP source documents.
class MockBranch {
  /// Stable branch identifier (for example `BR-SALEM`).
  final String branchId;

  /// Human-readable branch name (for example `Salem Branch`).
  final String branchName;

  /// Creates a [MockBranch].
  const MockBranch({required this.branchId, required this.branchName});
}

/// Immutable catalog entry keeping product IDs, names, units, and integer-paise
/// rates consistent across all mock sales and purchase invoices.
class MockProductCatalogItem {
  /// Stable product or raw-material identifier (for example `PRD-SOF-001`).
  final String productId;

  /// Canonical product or material display name.
  final String productName;

  /// Unit of measure (`Pieces`, `CFT`, `Sheets`, `Meters`, `Blocks`, `Pairs`,
  /// `Litres`).
  final String unit;

  /// Standard selling unit price in integer paise (`100 paise = ₹1`).
  final int unitPricePaise;

  /// Standard purchase unit cost in integer paise (`100 paise = ₹1`).
  final int unitCostPaise;

  /// Creates a [MockProductCatalogItem].
  const MockProductCatalogItem({
    required this.productId,
    required this.productName,
    required this.unit,
    required this.unitPricePaise,
    required this.unitCostPaise,
  });

  /// Builds a [ReturnSourceLineItem] tied to this catalog item using scaled
  /// integer milli-units (`1000` = `1.000`).
  ReturnSourceLineItem toSourceLineItem({
    required String lineId,
    required int quantityMillis,
    int? overrideUnitPricePaise,
    int? overrideUnitCostPaise,
  }) {
    return ReturnSourceLineItem(
      lineId: lineId,
      productId: productId,
      productName: productName,
      unit: unit,
      originalQuantityMillis: quantityMillis,
      unitPricePaise: overrideUnitPricePaise ?? unitPricePaise,
      unitCostPaise: overrideUnitCostPaise ?? unitCostPaise,
    );
  }
}

/// Centralized, internally consistent mock ERP source data for the Product
/// Return Management module.
///
/// Kept independent from existing UI screen state (`invoices_screen.dart`,
/// `purchases_screen.dart`, `customers_screen.dart`, `products_screen.dart`,
/// `inventory_screen.dart`) so those modules remain untouched.
class ReturnsMockData {
  ReturnsMockData._();

  // =====================================================
  // BRANCHES
  // =====================================================

  /// Main factory & warehouse branch.
  static const MockBranch mainBranch = MockBranch(
    branchId: 'BR-MAIN',
    branchName: 'Main Branch',
  );

  /// Salem showroom & dispatch branch.
  static const MockBranch salemBranch = MockBranch(
    branchId: 'BR-SALEM',
    branchName: 'Salem Branch',
  );

  /// Chennai showroom branch.
  static const MockBranch chennaiBranch = MockBranch(
    branchId: 'BR-CHENNAI',
    branchName: 'Chennai Branch',
  );

  /// Coimbatore regional branch.
  static const MockBranch coimbatoreBranch = MockBranch(
    branchId: 'BR-COIMBATORE',
    branchName: 'Coimbatore Branch',
  );

  /// All active branches referenced by mock documents.
  static const List<MockBranch> branches = [
    mainBranch,
    salemBranch,
    chennaiBranch,
    coimbatoreBranch,
  ];

  // =====================================================
  // CUSTOMERS
  // =====================================================

  static final ReturnSourceParty _customerSriLakshmi = ReturnSourceParty(
    partyId: 'CUS-1001',
    name: 'Sri Lakshmi Furniture',
    phone: '9876543210',
    email: 'accounts@srilakshmifurniture.in',
    address: '45, Five Roads, Salem, Tamil Nadu',
    gstNumber: '33AABCS1234F1Z5',
  );

  static final ReturnSourceParty _customerRoyalInteriors = ReturnSourceParty(
    partyId: 'CUS-1002',
    name: 'Royal Interiors',
    phone: '9876543213',
    email: 'procurement@royalinteriors.in',
    address: '20, Industrial Estate, Erode, Tamil Nadu',
    gstNumber: '33FGHIJ5678K1Z2',
  );

  static final ReturnSourceParty _customerModernHome = ReturnSourceParty(
    partyId: 'CUS-1003',
    name: 'Modern Home Collections',
    phone: '9876543215',
    email: 'orders@modernhome.in',
    address: '88, Market Street, Madurai, Tamil Nadu',
    gstNumber: '33KLMNO9876P1Z9',
  );

  static final ReturnSourceParty _customerArunKumar = ReturnSourceParty(
    partyId: 'CUS-1004',
    name: 'Arun Kumar',
    phone: '9876501234',
    email: 'arun.kumar@gmail.com',
    address: '12, Anna Nagar, Salem, Tamil Nadu',
  );

  /// Consistent mock customer master records.
  static final List<ReturnSourceParty> customers = List.unmodifiable([
    _customerSriLakshmi,
    _customerRoyalInteriors,
    _customerModernHome,
    _customerArunKumar,
  ]);

  // =====================================================
  // SUPPLIERS
  // =====================================================

  static final ReturnSourceParty _supplierTimber = ReturnSourceParty(
    partyId: 'SUP-2001',
    name: 'Tamil Nadu Timber Suppliers',
    phone: '9443123456',
    email: 'sales@tntimber.in',
    address: '18, Timber Yard Road, Pollachi, Tamil Nadu',
    gstNumber: '33AAACT4321D1Z8',
  );

  static final ReturnSourceParty _supplierHardware = ReturnSourceParty(
    partyId: 'SUP-2002',
    name: 'Sri Hardware Traders',
    phone: '9442234567',
    email: 'billing@srihardware.in',
    address: '72, Mill Road, Coimbatore, Tamil Nadu',
    gstNumber: '33BBBSH5432E1Z1',
  );

  static final ReturnSourceParty _supplierFoamCushion = ReturnSourceParty(
    partyId: 'SUP-2003',
    name: 'Foam & Cushion Industries',
    phone: '9445345678',
    email: 'dispatch@foamcushion.in',
    address: '14, SIDCO Industrial Estate, Chennai, Tamil Nadu',
    gstNumber: '33CCCFC6543G1Z4',
  );

  static final ReturnSourceParty _supplierPaintPolish = ReturnSourceParty(
    partyId: 'SUP-2004',
    name: 'Lakshmi Paint & Polish',
    phone: '9444456789',
    email: 'support@lakshmipolish.in',
    address: '9, Bypass Road, Salem, Tamil Nadu',
    gstNumber: '33DDDLP7654H1Z7',
  );

  /// Consistent mock supplier master records.
  static final List<ReturnSourceParty> suppliers = List.unmodifiable([
    _supplierTimber,
    _supplierHardware,
    _supplierFoamCushion,
    _supplierPaintPolish,
  ]);

  // =====================================================
  // PRODUCT CATALOG
  // =====================================================

  static const MockProductCatalogItem _sofaThreeSeater = MockProductCatalogItem(
    productId: 'PRD-SOF-001',
    productName: 'Premium 3 Seater Sofa',
    unit: 'Pieces',
    unitPricePaise: 4500100, // ₹45,000.00
    unitCostPaise: 3200000, // ₹32,000.00
  );

  static const MockProductCatalogItem _diningTableSixSeater =
      MockProductCatalogItem(
        productId: 'PRD-TBL-001',
        productName: 'Dining Table - 6 Seater',
        unit: 'Pieces',
        unitPricePaise: 4200000, // ₹42,000.00
        unitCostPaise: 2950010, // ₹29,500.00
      );

  static const MockProductCatalogItem _kingSizeBed = MockProductCatalogItem(
    productId: 'PRD-BED-001',
    productName: 'King Size Wooden Bed',
    unit: 'Pieces',
    unitPricePaise: 5500100, // ₹55,000.00
    unitCostPaise: 3900000, // ₹39,000.00
  );

  static const MockProductCatalogItem _wardrobeFourDoor =
      MockProductCatalogItem(
        productId: 'PRD-WRD-001',
        productName: '4 Door Wardrobe',
        unit: 'Pieces',
        unitPricePaise: 3800000, // ₹38,000.00
        unitCostPaise: 2700000, // ₹27,000.00
      );

  static const MockProductCatalogItem _classicChair = MockProductCatalogItem(
    productId: 'PRD-CHR-001',
    productName: 'Classic Wooden Chair',
    unit: 'Pieces',
    unitPricePaise: 850010, // ₹8,500.00
    unitCostPaise: 580000, // ₹5,800.00
  );

  static const MockProductCatalogItem _officeChair = MockProductCatalogItem(
    productId: 'PRD-OFC-001',
    productName: 'Executive Office Chair',
    unit: 'Pieces',
    unitPricePaise: 1250010, // ₹12,500.00
    unitCostPaise: 860000, // ₹8,600.00
  );

  static const MockProductCatalogItem _teakWood = MockProductCatalogItem(
    productId: 'MAT-WOD-001',
    productName: 'Teak Wood',
    unit: 'CFT',
    unitPricePaise: 150010, // ₹1,500.00
    unitCostPaise: 120000, // ₹1,200.00
  );

  static const MockProductCatalogItem _plywoodSheets = MockProductCatalogItem(
    productId: 'MAT-PLY-001',
    productName: 'Plywood Sheets',
    unit: 'Sheets',
    unitPricePaise: 105001, // ₹1,050.00
    unitCostPaise: 85001, // ₹850.00
  );

  static const MockProductCatalogItem _upholsteryFabric =
      MockProductCatalogItem(
        productId: 'MAT-FAB-001',
        productName: 'Upholstery Fabric',
        unit: 'Meters',
        unitPricePaise: 60000, // ₹600.00
        unitCostPaise: 45001, // ₹450.00
      );

  static const MockProductCatalogItem _highDensityFoam = MockProductCatalogItem(
    productId: 'MAT-FOM-001',
    productName: 'High Density Foam',
    unit: 'Blocks',
    unitPricePaise: 90000, // ₹900.00
    unitCostPaise: 70000, // ₹700.00
  );

  static const MockProductCatalogItem _drawerSlides = MockProductCatalogItem(
    productId: 'MAT-HRD-001',
    productName: 'Drawer Slides',
    unit: 'Pairs',
    unitPricePaise: 35001, // ₹350.00
    unitCostPaise: 25001, // ₹250.00
  );

  static const MockProductCatalogItem _woodPolish = MockProductCatalogItem(
    productId: 'MAT-POL-001',
    productName: 'Wood Polish',
    unit: 'Litres',
    unitPricePaise: 115001, // ₹1,150.00
    unitCostPaise: 90000, // ₹900.00
  );

  /// Canonical catalog of furniture and raw-material items.
  static const List<MockProductCatalogItem> products = [
    _sofaThreeSeater,
    _diningTableSixSeater,
    _kingSizeBed,
    _wardrobeFourDoor,
    _classicChair,
    _officeChair,
    _teakWood,
    _plywoodSheets,
    _upholsteryFabric,
    _highDensityFoam,
    _drawerSlides,
    _woodPolish,
  ];

  // =====================================================
  // RETURNABLE SALES INVOICES (NO DRAFT OR CANCELLED)
  // =====================================================

  /// Returnable sales invoices (`Issued`, `Partially Paid`, and `Paid`).
  static final List<ReturnSourceDocument> salesInvoices = List.unmodifiable([
    ReturnSourceDocument(
      documentId: 'DOC-INV-2026-001',
      documentNumber: 'INV-2026-001',
      returnType: ReturnType.sales,
      branchId: salemBranch.branchId,
      branchName: salemBranch.branchName,
      documentDate: DateTime(2026, 11, 20, 10, 30),
      party: _customerSriLakshmi,
      documentStatus: 'Partially Paid',
      items: [
        _sofaThreeSeater.toSourceLineItem(
          lineId: 'INV-2026-001-L1',
          quantityMillis: 2000, // 2 Pieces
        ),
        _diningTableSixSeater.toSourceLineItem(
          lineId: 'INV-2026-001-L2',
          quantityMillis: 1000, // 1 Piece
        ),
        _classicChair.toSourceLineItem(
          lineId: 'INV-2026-001-L3',
          quantityMillis: 6000, // 6 Pieces
        ),
      ],
    ),
    ReturnSourceDocument(
      documentId: 'DOC-INV-2026-002',
      documentNumber: 'INV-2026-002',
      returnType: ReturnType.sales,
      branchId: chennaiBranch.branchId,
      branchName: chennaiBranch.branchName,
      documentDate: DateTime(2026, 11, 22, 14, 15),
      party: _customerRoyalInteriors,
      documentStatus: 'Issued',
      items: [
        _kingSizeBed.toSourceLineItem(
          lineId: 'INV-2026-002-L1',
          quantityMillis: 2000, // 2 Pieces
        ),
        _wardrobeFourDoor.toSourceLineItem(
          lineId: 'INV-2026-002-L2',
          quantityMillis: 1000, // 1 Piece
        ),
      ],
    ),
    ReturnSourceDocument(
      documentId: 'DOC-INV-2026-003',
      documentNumber: 'INV-2026-003',
      returnType: ReturnType.sales,
      branchId: coimbatoreBranch.branchId,
      branchName: coimbatoreBranch.branchName,
      documentDate: DateTime(2026, 11, 18, 16, 45),
      party: _customerModernHome,
      documentStatus: 'Paid',
      items: [
        _officeChair.toSourceLineItem(
          lineId: 'INV-2026-003-L1',
          quantityMillis: 5001, // 5 Pieces
        ),
        _classicChair.toSourceLineItem(
          lineId: 'INV-2026-003-L2',
          quantityMillis: 4000, // 4 Pieces
        ),
      ],
    ),
    ReturnSourceDocument(
      documentId: 'DOC-INV-2026-004',
      documentNumber: 'INV-2026-004',
      returnType: ReturnType.sales,
      branchId: mainBranch.branchId,
      branchName: mainBranch.branchName,
      documentDate: DateTime(2026, 11, 26, 11, 20),
      party: _customerArunKumar,
      documentStatus: 'Paid',
      items: [
        _sofaThreeSeater.toSourceLineItem(
          lineId: 'INV-2026-004-L1',
          quantityMillis: 1000, // 1 Piece
        ),
        _upholsteryFabric.toSourceLineItem(
          lineId: 'INV-2026-004-L2',
          quantityMillis: 4500, // 4.5 Meters
        ),
      ],
    ),
  ]);

  // =====================================================
  // RETURNABLE PURCHASE INVOICES
  // =====================================================

  /// Returnable supplier purchase bills (including fractional raw materials).
  static final List<ReturnSourceDocument> purchaseInvoices = List.unmodifiable([
    ReturnSourceDocument(
      documentId: 'DOC-PUR-2026-001',
      documentNumber: 'PUR-2026-001',
      returnType: ReturnType.purchase,
      branchId: mainBranch.branchId,
      branchName: mainBranch.branchName,
      documentDate: DateTime(2026, 11, 27, 9, 45),
      party: _supplierTimber,
      documentStatus: 'Partial',
      items: [
        _teakWood.toSourceLineItem(
          lineId: 'PUR-2026-001-L1',
          quantityMillis: 50500, // 50.5 CFT
        ),
        _plywoodSheets.toSourceLineItem(
          lineId: 'PUR-2026-001-L2',
          quantityMillis: 20000, // 20 Sheets
        ),
      ],
    ),
    ReturnSourceDocument(
      documentId: 'DOC-PUR-2026-002',
      documentNumber: 'PUR-2026-002',
      returnType: ReturnType.purchase,
      branchId: chennaiBranch.branchId,
      branchName: chennaiBranch.branchName,
      documentDate: DateTime(2026, 11, 25, 13, 10),
      party: _supplierHardware,
      documentStatus: 'Paid',
      items: [
        _drawerSlides.toSourceLineItem(
          lineId: 'PUR-2026-002-L1',
          quantityMillis: 100000, // 100 Pairs
        ),
        _officeChair.toSourceLineItem(
          lineId: 'PUR-2026-002-L2',
          quantityMillis: 4000, // 4 Pieces
        ),
      ],
    ),
    ReturnSourceDocument(
      documentId: 'DOC-PUR-2026-003',
      documentNumber: 'PUR-2026-003',
      returnType: ReturnType.purchase,
      branchId: coimbatoreBranch.branchId,
      branchName: coimbatoreBranch.branchName,
      documentDate: DateTime(2026, 11, 23, 15, 30),
      party: _supplierFoamCushion,
      documentStatus: 'Received',
      items: [
        _highDensityFoam.toSourceLineItem(
          lineId: 'PUR-2026-003-L1',
          quantityMillis: 30000, // 30 Blocks
        ),
        _upholsteryFabric.toSourceLineItem(
          lineId: 'PUR-2026-003-L2',
          quantityMillis: 42750, // 42.75 Meters
        ),
      ],
    ),
    ReturnSourceDocument(
      documentId: 'DOC-PUR-2026-004',
      documentNumber: 'PUR-2026-004',
      returnType: ReturnType.purchase,
      branchId: salemBranch.branchId,
      branchName: salemBranch.branchName,
      documentDate: DateTime(2026, 11, 20, 12, 0),
      party: _supplierPaintPolish,
      documentStatus: 'Partial',
      items: [
        _woodPolish.toSourceLineItem(
          lineId: 'PUR-2026-004-L1',
          quantityMillis: 15250, // 15.25 Litres
        ),
      ],
    ),
  ]);

  /// Combined list of all returnable sales and purchase source documents.
  static final List<ReturnSourceDocument> allSourceDocuments =
      List.unmodifiable([...salesInvoices, ...purchaseInvoices]);
}
