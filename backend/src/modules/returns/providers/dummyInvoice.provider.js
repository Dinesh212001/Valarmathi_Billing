const QUANTITY_SCALE_FACTOR = 1000;

/**
 * Dummy invoice data is strictly development-only.
 * Never available when NODE_ENV === 'production', even if RETURNS_DUMMY_INVOICES=true.
 */
const isDummyInvoicesEnabled = (envObj = process.env) => {
  const nodeEnv = String(envObj.NODE_ENV || 'development').trim().toLowerCase();
  if (nodeEnv === 'production') {
    return false;
  }
  const flag = String(envObj.RETURNS_DUMMY_INVOICES || '').trim().toLowerCase();
  return flag === 'true';
};

const buildDummySalesInvoice = ({ branchId = 1 } = {}) => ({
  documentId: '101',
  documentNumber: 'SI-00101',
  returnType: 'sales',
  branchId: String(branchId),
  branchName: 'Main Branch',
  documentDate: '2026-12-01T00:00:00.000Z',
  documentStatus: 'completed',
  grandTotal: 2500,
  party: {
    partyId: '25',
    name: 'Demo Customer',
    phone: '9876543210',
    email: null,
    address: null,
    gstNumber: null,
  },
  items: [
    {
      lineId: '1001',
      productId: '12',
      productCode: 'PRD-012',
      productName: 'Cotton Shirt',
      unit: 'Pc(s)',
      originalQuantityMillis: 10 * QUANTITY_SCALE_FACTOR,
      reservedQuantityMillis: 2 * QUANTITY_SCALE_FACTOR,
      remainingQuantityMillis: 8 * QUANTITY_SCALE_FACTOR,
      quantityScaleFactor: QUANTITY_SCALE_FACTOR,
      unitPricePaise: 25001,
      rate: 250,
      gstRate: 0,
      lineTotal: 2500,
    },
  ],
});

const buildDummyPurchaseInvoice = ({ branchId = 1 } = {}) => ({
  documentId: '201',
  documentNumber: 'PI-00201',
  returnType: 'purchase',
  branchId: String(branchId),
  branchName: 'Main Branch',
  documentDate: '2026-12-01T00:00:00.000Z',
  documentStatus: 'received',
  grandTotal: 3600,
  party: {
    partyId: '35',
    name: 'Demo Supplier',
    phone: '9876501234',
    email: null,
    address: null,
    gstNumber: null,
  },
  items: [
    {
      lineId: '2001',
      productId: '12',
      productCode: 'PRD-012',
      productName: 'Cotton Shirt',
      unit: 'Pc(s)',
      originalQuantityMillis: 20 * QUANTITY_SCALE_FACTOR,
      reservedQuantityMillis: 0,
      remainingQuantityMillis: 20 * QUANTITY_SCALE_FACTOR,
      quantityScaleFactor: QUANTITY_SCALE_FACTOR,
      unitPricePaise: 18000,
      unitCostPaise: 18000,
      rate: 180,
      gstRate: 0,
      lineTotal: 3600,
    },
  ],
});

const matchesFilter = (doc, { search, partyId }) => {
  if (partyId !== undefined && partyId !== null && doc.party.partyId !== String(partyId)) {
    return false;
  }
  if (search) {
    const q = String(search).trim().toLowerCase();
    const docNo = doc.documentNumber.toLowerCase();
    const partyName = doc.party.name.toLowerCase();
    if (!docNo.includes(q) && !partyName.includes(q)) {
      return false;
    }
  }
  return true;
};

const getDummyEligibleSalesInvoices = ({
  accountIds = [1],
  search = null,
  customerId = null,
  envObj = process.env,
} = {}) => {
  if (!isDummyInvoicesEnabled(envObj)) return [];
  const branchId = Array.isArray(accountIds) && accountIds.length > 0 ? accountIds[0] : 1;
  const doc = buildDummySalesInvoice({ branchId });
  return matchesFilter(doc, { search, partyId: customerId }) ? [doc] : [];
};

const getDummyEligiblePurchaseInvoices = ({
  accountIds = [1],
  search = null,
  supplierId = null,
  envObj = process.env,
} = {}) => {
  if (!isDummyInvoicesEnabled(envObj)) return [];
  const branchId = Array.isArray(accountIds) && accountIds.length > 0 ? accountIds[0] : 1;
  const doc = buildDummyPurchaseInvoice({ branchId });
  return matchesFilter(doc, { search, partyId: supplierId }) ? [doc] : [];
};

module.exports = {
  isDummyInvoicesEnabled,
  getDummyEligibleSalesInvoices,
  getDummyEligiblePurchaseInvoices,
};
