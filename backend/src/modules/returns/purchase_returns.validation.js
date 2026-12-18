const ApiError = require('../../utils/ApiError');

const QUANTITY_SCALE_FACTOR = 1000;

const PURCHASE_SETTLEMENT_METHOD_MAP = {
  refundReceived: 'refund_received',
  refund_received: 'refund_received',
  supplierCreditNote: 'supplier_credit_note',
  supplier_credit_note: 'supplier_credit_note',
  debitAdjustment: 'debit_adjustment',
  debit_adjustment: 'debit_adjustment',
  adjustNextPurchase: 'adjust_next_purchase',
  adjust_next_purchase: 'adjust_next_purchase',
};

const ALLOWED_RETURN_STATUSES = new Set([
  'pending',
  'approved',
  'rejected',
  'cancelled',
  'completed',
]);

const ALLOWED_STOCK_STATUSES = new Set([
  'pending',
  'ready',
  'readyForDispatch',
  'completed',
  'cancelled',
]);

const ALLOWED_SETTLEMENT_STATUSES = new Set([
  'pending',
  'partial',
  'completed',
  'cancelled',
]);

const ALLOWED_SORT_FIELDS = new Set([
  'createdAt',
  'returnDate',
  'returnNumber',
  'totalAmount',
  'status',
]);

const parsePositiveInt = (value, fieldName) => {
  if (typeof value === 'number') {
    if (!Number.isInteger(value) || value <= 0) {
      throw ApiError.badRequest(`${fieldName} must be a positive integer`);
    }
    return value;
  }
  if (typeof value === 'string' && /^\d+$/.test(value.trim())) {
    const parsed = Number(value.trim());
    if (Number.isSafeInteger(parsed) && parsed > 0) {
      return parsed;
    }
  }
  throw ApiError.badRequest(`${fieldName} must be a positive integer`);
};

const parseOptionalString = (value) => {
  if (value === undefined || value === null) return null;
  if (typeof value !== 'string') {
    throw ApiError.badRequest('Expected string value');
  }
  const trimmed = value.trim();
  return trimmed.length > 0 ? trimmed : null;
};

const parseIsoDate = (value, fieldName) => {
  if (typeof value !== 'string' || !value.trim()) {
    throw ApiError.badRequest(`${fieldName} is required (YYYY-MM-DD or ISO-8601)`);
  }
  const trimmed = value.trim();
  const datePart = trimmed.slice(0, 10);
  if (!/^\d{4}-\d{2}-\d{2}$/.test(datePart)) {
    throw ApiError.badRequest(`${fieldName} must be a valid date`);
  }
  const parsed = new Date(`${datePart}T00:00:00.000Z`);
  if (Number.isNaN(parsed.getTime()) || parsed.toISOString().slice(0, 10) !== datePart) {
    throw ApiError.badRequest(`${fieldName} must be a valid calendar date`);
  }
  return datePart;
};

const quantityToMillis = (quantity, fieldName) => {
  if (typeof quantity !== 'number' || !Number.isFinite(quantity) || quantity <= 0) {
    throw ApiError.badRequest(`${fieldName} must be a positive number`);
  }
  const scaled = quantity * QUANTITY_SCALE_FACTOR;
  const rounded = Math.round(scaled);
  if (Math.abs(scaled - rounded) > 1e-6 || rounded <= 0) {
    throw ApiError.badRequest(`${fieldName} supports at most 3 decimal places`);
  }
  return rounded;
};

const parsePositiveMillis = (millis, fieldName) => {
  if (typeof millis !== 'number' || !Number.isInteger(millis) || millis <= 0) {
    throw ApiError.badRequest(`${fieldName} must be a positive integer in milli-units`);
  }
  return millis;
};

const parseNonNegativeMillis = (millis, fieldName) => {
  if (typeof millis !== 'number' || !Number.isInteger(millis) || millis < 0) {
    throw ApiError.badRequest(`${fieldName} must be a non-negative integer in milli-units`);
  }
  return millis;
};

const nonNegativeQuantityToMillis = (quantity, fieldName) => {
  if (typeof quantity !== 'number' || !Number.isFinite(quantity) || quantity < 0) {
    throw ApiError.badRequest(`${fieldName} must be a non-negative number`);
  }
  if (quantity === 0) return 0;
  const scaled = quantity * QUANTITY_SCALE_FACTOR;
  const rounded = Math.round(scaled);
  if (Math.abs(scaled - rounded) > 1e-6) {
    throw ApiError.badRequest(`${fieldName} supports at most 3 decimal places`);
  }
  return rounded;
};

const readNonNegativeQtyMillis = (entry, millisKey, decimalKey, itemLabel) => {
  if (entry[millisKey] !== undefined && entry[millisKey] !== null) {
    return parseNonNegativeMillis(entry[millisKey], `${itemLabel}.${millisKey}`);
  }
  if (entry[decimalKey] !== undefined && entry[decimalKey] !== null) {
    return nonNegativeQuantityToMillis(entry[decimalKey], `${itemLabel}.${decimalKey}`);
  }
  throw ApiError.badRequest(`${itemLabel} must include ${decimalKey} or ${millisKey}`);
};

const validateCreatePurchaseReturn = (req, res, next) => {
  const body = req.body;
  if (!body || typeof body !== 'object' || Array.isArray(body)) {
    throw ApiError.badRequest('Request body must be a JSON object');
  }

  const rawPurchaseId = body.purchaseId !== undefined ? body.purchaseId : body.sourceDocumentId;
  const purchaseId = parsePositiveInt(rawPurchaseId, 'purchaseId');
  const supplierId =
    body.supplierId !== undefined && body.supplierId !== null
      ? parsePositiveInt(body.supplierId, 'supplierId')
      : null;
  const returnDate = parseIsoDate(body.returnDate, 'returnDate');

  if (typeof body.reason !== 'string' || !body.reason.trim()) {
    throw ApiError.badRequest('reason is required');
  }
  const reason = body.reason.trim();
  if (reason.length > 500) {
    throw ApiError.badRequest('reason must not exceed 500 characters');
  }

  const notes = parseOptionalString(body.notes);
  const clientRequestId = parseOptionalString(body.clientRequestId);

  let preferredSettlementMethod = null;
  if (body.preferredSettlementMethod !== undefined && body.preferredSettlementMethod !== null) {
    const mapped = PURCHASE_SETTLEMENT_METHOD_MAP[body.preferredSettlementMethod];
    if (!mapped) {
      throw ApiError.badRequest(
        `Invalid preferredSettlementMethod "${body.preferredSettlementMethod}"`
      );
    }
    preferredSettlementMethod = mapped;
  }

  const normalizedItems = [];
  const seenItemIds = new Set();

  if (Array.isArray(body.items)) {
    if (body.items.length === 0) {
      throw ApiError.badRequest('items must contain at least one item');
    }
    for (let idx = 0; idx < body.items.length; idx += 1) {
      const entry = body.items[idx];
      if (!entry || typeof entry !== 'object' || Array.isArray(entry)) {
        throw ApiError.badRequest(`items[${idx}] must be an object`);
      }
      const rawLineId = entry.purchaseItemId !== undefined ? entry.purchaseItemId : entry.lineId;
      const purchaseItemId = parsePositiveInt(rawLineId, `items[${idx}].purchaseItemId`);
      if (seenItemIds.has(purchaseItemId)) {
        throw ApiError.badRequest(`Duplicate purchaseItemId ${purchaseItemId}`);
      }
      seenItemIds.add(purchaseItemId);

      let millis;
      if (entry.requestedQuantityMillis !== undefined && entry.requestedQuantityMillis !== null) {
        millis = parsePositiveMillis(
          entry.requestedQuantityMillis,
          `items[${idx}].requestedQuantityMillis`
        );
      } else if (entry.requestedQuantity !== undefined && entry.requestedQuantity !== null) {
        millis = quantityToMillis(entry.requestedQuantity, `items[${idx}].requestedQuantity`);
      } else {
        throw ApiError.badRequest(
          `items[${idx}] must include requestedQuantity or requestedQuantityMillis`
        );
      }

      normalizedItems.push({
        purchaseItemId,
        requestedQuantityMillis: millis,
        requestedQuantity: millis / QUANTITY_SCALE_FACTOR,
      });
    }
  } else if (
    body.requestedQuantitiesMillisByLineId &&
    typeof body.requestedQuantitiesMillisByLineId === 'object' &&
    !Array.isArray(body.requestedQuantitiesMillisByLineId)
  ) {
    const entries = Object.entries(body.requestedQuantitiesMillisByLineId);
    if (entries.length === 0) {
      throw ApiError.badRequest('requestedQuantitiesMillisByLineId must contain at least one item');
    }
    for (const [rawLineId, rawMillis] of entries) {
      const purchaseItemId = parsePositiveInt(rawLineId, 'lineId');
      if (seenItemIds.has(purchaseItemId)) {
        throw ApiError.badRequest(`Duplicate purchaseItemId ${purchaseItemId}`);
      }
      seenItemIds.add(purchaseItemId);
      const millis = parsePositiveMillis(
        rawMillis,
        `requestedQuantitiesMillisByLineId[${rawLineId}]`
      );
      normalizedItems.push({
        purchaseItemId,
        requestedQuantityMillis: millis,
        requestedQuantity: millis / QUANTITY_SCALE_FACTOR,
      });
    }
  } else {
    throw ApiError.badRequest('items array (or requestedQuantitiesMillisByLineId map) is required');
  }

  req.validatedBody = {
    purchaseId,
    supplierId,
    returnDate,
    reason,
    notes,
    preferredSettlementMethod,
    clientRequestId,
    items: normalizedItems,
  };
  next();
};

const validateApprovePurchaseReturn = (req, res, next) => {
  const returnId = parsePositiveInt(req.params.returnId, 'returnId');

  const body = req.body;
  if (!body || typeof body !== 'object' || Array.isArray(body)) {
    throw ApiError.badRequest('Request body must be a JSON object');
  }

  const notes = parseOptionalString(body.notes);

  if (!Array.isArray(body.items) || body.items.length === 0) {
    throw ApiError.badRequest('items must be a non-empty array');
  }

  const seenItemIds = new Set();
  const normalizedItems = [];

  for (let idx = 0; idx < body.items.length; idx += 1) {
    const entry = body.items[idx];
    if (!entry || typeof entry !== 'object' || Array.isArray(entry)) {
      throw ApiError.badRequest(`items[${idx}] must be an object`);
    }
    const label = `items[${idx}]`;
    const returnItemId = parsePositiveInt(entry.returnItemId, `${label}.returnItemId`);
    if (seenItemIds.has(returnItemId)) {
      throw ApiError.badRequest(`Duplicate returnItemId ${returnItemId} in items`);
    }
    seenItemIds.add(returnItemId);

    const approvedQuantityMillis = readNonNegativeQtyMillis(
      entry,
      'approvedQuantityMillis',
      'approvedQuantity',
      label
    );
    const resalableQuantityMillis = readNonNegativeQtyMillis(
      entry,
      'resalableQuantityMillis',
      'resalableQuantity',
      label
    );
    const damagedQuantityMillis = readNonNegativeQtyMillis(
      entry,
      'damagedQuantityMillis',
      'damagedQuantity',
      label
    );

    if (typeof entry.isConditionInspected !== 'boolean') {
      throw ApiError.badRequest(`${label}.isConditionInspected must be a boolean`);
    }

    const inspectionNotes = parseOptionalString(entry.inspectionNotes);

    normalizedItems.push({
      returnItemId,
      approvedQuantityMillis,
      approvedQuantity: approvedQuantityMillis / QUANTITY_SCALE_FACTOR,
      resalableQuantityMillis,
      resalableQuantity: resalableQuantityMillis / QUANTITY_SCALE_FACTOR,
      damagedQuantityMillis,
      damagedQuantity: damagedQuantityMillis / QUANTITY_SCALE_FACTOR,
      isConditionInspected: entry.isConditionInspected,
      inspectionNotes,
    });
  }

  req.validatedParams = { returnId };
  req.validatedBody = {
    notes,
    items: normalizedItems,
  };
  next();
};

const validateRejectPurchaseReturn = (req, res, next) => {
  const returnId = parsePositiveInt(req.params.returnId, 'returnId');

  const body = req.body;
  if (!body || typeof body !== 'object' || Array.isArray(body)) {
    throw ApiError.badRequest('Request body must be a JSON object');
  }

  if (typeof body.rejectionReason !== 'string' || !body.rejectionReason.trim()) {
    throw ApiError.badRequest('rejectionReason is required');
  }
  const rejectionReason = body.rejectionReason.trim();
  if (rejectionReason.length > 500) {
    throw ApiError.badRequest('rejectionReason must not exceed 500 characters');
  }

  req.validatedParams = { returnId };
  req.validatedBody = { rejectionReason };
  next();
};

const validateCancelPurchaseReturn = (req, res, next) => {
  const returnId = parsePositiveInt(req.params.returnId, 'returnId');

  const body = req.body;
  if (!body || typeof body !== 'object' || Array.isArray(body)) {
    throw ApiError.badRequest('Request body must be a JSON object');
  }

  const rawReason = body.cancellationReason !== undefined ? body.cancellationReason : body.reason;
  if (typeof rawReason !== 'string' || !rawReason.trim()) {
    throw ApiError.badRequest('cancellationReason is required');
  }
  const cancellationReason = rawReason.trim();
  if (cancellationReason.length > 500) {
    throw ApiError.badRequest('cancellationReason must not exceed 500 characters');
  }

  req.validatedParams = { returnId };
  req.validatedBody = { cancellationReason };
  next();
};

const validatePreparePurchaseReturnDispatch = (req, res, next) => {
  const returnId = parsePositiveInt(req.params.returnId, 'returnId');

  const body = req.body === undefined ? {} : req.body;
  if (!body || typeof body !== 'object' || Array.isArray(body)) {
    throw ApiError.badRequest('Request body must be a JSON object');
  }

  const dispatchCarrier = parseOptionalString(body.dispatchCarrier);
  if (dispatchCarrier && dispatchCarrier.length > 200) {
    throw ApiError.badRequest('dispatchCarrier must not exceed 200 characters');
  }

  const dispatchReference = parseOptionalString(body.dispatchReference);
  if (dispatchReference && dispatchReference.length > 200) {
    throw ApiError.badRequest('dispatchReference must not exceed 200 characters');
  }

  const notes = parseOptionalString(body.notes);
  if (notes && notes.length > 500) {
    throw ApiError.badRequest('notes must not exceed 500 characters');
  }

  req.validatedParams = { returnId };
  req.validatedBody = { dispatchCarrier, dispatchReference, notes };
  next();
};

const validateDispatchPurchaseReturn = (req, res, next) => {
  const returnId = parsePositiveInt(req.params.returnId, 'returnId');

  const body = req.body === undefined ? {} : req.body;
  if (!body || typeof body !== 'object' || Array.isArray(body)) {
    throw ApiError.badRequest('Request body must be a JSON object');
  }

  const dispatchCarrier = parseOptionalString(body.dispatchCarrier);
  if (dispatchCarrier && dispatchCarrier.length > 200) {
    throw ApiError.badRequest('dispatchCarrier must not exceed 200 characters');
  }

  const dispatchReference = parseOptionalString(body.dispatchReference);
  if (dispatchReference && dispatchReference.length > 200) {
    throw ApiError.badRequest('dispatchReference must not exceed 200 characters');
  }

  req.validatedParams = { returnId };
  req.validatedBody = { dispatchCarrier, dispatchReference };
  next();
};

const validateSettlePurchaseReturn = (req, res, next) => {
  const returnId = parsePositiveInt(req.params.returnId, 'returnId');

  const body = req.body;
  if (!body || typeof body !== 'object' || Array.isArray(body)) {
    throw ApiError.badRequest('Request body must be a JSON object');
  }

  if (typeof body.method !== 'string' || !body.method.trim()) {
    throw ApiError.badRequest('method is required');
  }
  const rawMethod = body.method.trim();
  const method = PURCHASE_SETTLEMENT_METHOD_MAP[rawMethod] || null;
  if (!method) {
    throw ApiError.badRequest(`Unsupported settlement method "${rawMethod}" for purchase return`);
  }

  let amountPaise;
  if (body.amountPaise !== undefined && body.amountPaise !== null) {
    if (typeof body.amountPaise !== 'number' || !Number.isInteger(body.amountPaise) || body.amountPaise <= 0) {
      throw ApiError.badRequest('amountPaise must be a positive integer');
    }
    amountPaise = body.amountPaise;
  } else if (body.amount !== undefined && body.amount !== null) {
    if (typeof body.amount !== 'number' || !Number.isFinite(body.amount) || body.amount <= 0) {
      throw ApiError.badRequest('amount must be a positive number');
    }
    const scaled = body.amount * 100;
    const rounded = Math.round(scaled);
    if (Math.abs(scaled - rounded) > 1e-6 || rounded <= 0) {
      throw ApiError.badRequest('amount supports at most 2 decimal places');
    }
    amountPaise = rounded;
  } else {
    throw ApiError.badRequest('amount or amountPaise is required');
  }

  const referenceNumber = parseOptionalString(body.referenceNumber);
  if (referenceNumber && referenceNumber.length > 200) {
    throw ApiError.badRequest('referenceNumber must not exceed 200 characters');
  }

  const notes = parseOptionalString(body.notes);
  if (notes && notes.length > 500) {
    throw ApiError.badRequest('notes must not exceed 500 characters');
  }

  const clientRequestId = parseOptionalString(body.clientRequestId);

  req.validatedParams = { returnId };
  req.validatedBody = {
    method,
    amountPaise,
    amount: amountPaise / 100,
    referenceNumber,
    notes,
    clientRequestId,
  };
  next();
};

const validateCompletePurchaseReturn = (req, res, next) => {
  const returnId = parsePositiveInt(req.params.returnId, 'returnId');

  const body = req.body === undefined ? {} : req.body;
  if (!body || typeof body !== 'object' || Array.isArray(body)) {
    throw ApiError.badRequest('Request body must be a JSON object');
  }

  const notes = parseOptionalString(body.notes);
  if (notes && notes.length > 500) {
    throw ApiError.badRequest('notes must not exceed 500 characters');
  }

  req.validatedParams = { returnId };
  req.validatedBody = { notes };
  next();
};

const validateListPurchaseReturns = (req, res, next) => {
  const q = req.query || {};

  const search = typeof q.search === 'string' && q.search.trim() ? q.search.trim() : null;

  let status = null;
  if (q.status !== undefined && q.status !== '') {
    if (typeof q.status !== 'string' || !ALLOWED_RETURN_STATUSES.has(q.status.trim())) {
      throw ApiError.badRequest(`Invalid status "${q.status}"`);
    }
    status = q.status.trim();
  }

  let stockStatus = null;
  if (q.stockStatus !== undefined && q.stockStatus !== '') {
    if (typeof q.stockStatus !== 'string' || !ALLOWED_STOCK_STATUSES.has(q.stockStatus.trim())) {
      throw ApiError.badRequest(`Invalid stockStatus "${q.stockStatus}"`);
    }
    const raw = q.stockStatus.trim();
    stockStatus = raw === 'readyForDispatch' ? 'ready' : raw;
  }

  let settlementStatus = null;
  if (q.settlementStatus !== undefined && q.settlementStatus !== '') {
    if (
      typeof q.settlementStatus !== 'string' ||
      !ALLOWED_SETTLEMENT_STATUSES.has(q.settlementStatus.trim())
    ) {
      throw ApiError.badRequest(`Invalid settlementStatus "${q.settlementStatus}"`);
    }
    settlementStatus = q.settlementStatus.trim();
  }

  let supplierId = null;
  if (q.supplierId !== undefined && q.supplierId !== '') {
    supplierId = parsePositiveInt(q.supplierId, 'supplierId');
  }

  const fromDate = q.fromDate !== undefined && q.fromDate !== '' ? parseIsoDate(q.fromDate, 'fromDate') : null;
  const toDate = q.toDate !== undefined && q.toDate !== '' ? parseIsoDate(q.toDate, 'toDate') : null;
  if (fromDate && toDate && fromDate > toDate) {
    throw ApiError.badRequest('fromDate cannot be after toDate');
  }

  let page = 1;
  if (q.page !== undefined && q.page !== '') {
    page = parsePositiveInt(q.page, 'page');
  }

  let limit = 20;
  if (q.limit !== undefined && q.limit !== '') {
    limit = parsePositiveInt(q.limit, 'limit');
    if (limit > 100) {
      throw ApiError.badRequest('limit must not exceed 100');
    }
  }

  let sortBy = 'createdAt';
  if (q.sortBy !== undefined && q.sortBy !== '') {
    if (typeof q.sortBy !== 'string' || !ALLOWED_SORT_FIELDS.has(q.sortBy.trim())) {
      throw ApiError.badRequest(`Invalid sortBy "${q.sortBy}"`);
    }
    sortBy = q.sortBy.trim();
  }

  let sortOrder = 'DESC';
  if (q.sortOrder !== undefined && q.sortOrder !== '') {
    if (typeof q.sortOrder !== 'string') {
      throw ApiError.badRequest('sortOrder must be ASC or DESC');
    }
    const upper = q.sortOrder.trim().toUpperCase();
    if (upper !== 'ASC' && upper !== 'DESC') {
      throw ApiError.badRequest('sortOrder must be ASC or DESC');
    }
    sortOrder = upper;
  }

  const includeItems =
    q.includeItems === true ||
    (typeof q.includeItems === 'string' && q.includeItems.trim().toLowerCase() === 'true');

  req.validatedQuery = {
    search,
    status,
    stockStatus,
    settlementStatus,
    supplierId,
    fromDate,
    toDate,
    page,
    limit,
    sortBy,
    sortOrder,
    includeItems,
  };
  next();
};

const validateGetPurchaseReturnById = (req, res, next) => {
  const returnId = parsePositiveInt(req.params.returnId, 'returnId');
  req.validatedParams = { returnId };
  next();
};

const validateListEligiblePurchases = (req, res, next) => {
  const q = req.query || {};
  const search = typeof q.search === 'string' && q.search.trim() ? q.search.trim() : null;

  let supplierId = null;
  if (q.supplierId !== undefined && q.supplierId !== '') {
    supplierId = parsePositiveInt(q.supplierId, 'supplierId');
  }

  const dateFrom =
    q.dateFrom !== undefined && q.dateFrom !== ''
      ? parseIsoDate(q.dateFrom, 'dateFrom')
      : null;
  const dateTo =
    q.dateTo !== undefined && q.dateTo !== ''
      ? parseIsoDate(q.dateTo, 'dateTo')
      : null;
  if (dateFrom && dateTo && dateFrom > dateTo) {
    throw ApiError.badRequest('dateFrom cannot be after dateTo');
  }

  const status =
    typeof q.status === 'string' && q.status.trim() ? q.status.trim() : null;

  let page = 1;
  if (q.page !== undefined && q.page !== '') {
    page = parsePositiveInt(q.page, 'page');
  }

  let limit = 20;
  if (q.limit !== undefined && q.limit !== '') {
    limit = parsePositiveInt(q.limit, 'limit');
    if (limit > 100) {
      throw ApiError.badRequest('limit must not exceed 100');
    }
  }

  req.validatedQuery = { search, supplierId, dateFrom, dateTo, status, page, limit };
  next();
};

const validateGetBranchStock = (req, res, next) => {
  const branchId = parsePositiveInt(req.params.branchId, 'branchId');
  req.validatedParams = { branchId };
  next();
};

module.exports = {
  QUANTITY_SCALE_FACTOR,
  PURCHASE_SETTLEMENT_METHOD_MAP,
  validateCreatePurchaseReturn,
  validateApprovePurchaseReturn,
  validateRejectPurchaseReturn,
  validateCancelPurchaseReturn,
  validatePreparePurchaseReturnDispatch,
  validateDispatchPurchaseReturn,
  validateSettlePurchaseReturn,
  validateCompletePurchaseReturn,
  validateListPurchaseReturns,
  validateGetPurchaseReturnById,
  validateListEligiblePurchases,
  validateGetBranchStock,
};
