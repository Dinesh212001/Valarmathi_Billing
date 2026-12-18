const ApiError = require('../../utils/ApiError');

const QUANTITY_SCALE_FACTOR = 1000;

const SALES_SETTLEMENT_METHOD_MAP = {
  cash: 'cash',
  bankTransfer: 'bank_transfer',
  bank_transfer: 'bank_transfer',
  creditNote: 'credit_note',
  credit_note: 'credit_note',
};

const parsePositiveInt = (value, fieldName) => {
  if (typeof value === 'number') {
    if (Number.isInteger(value) && value > 0) return value;
    throw ApiError.badRequest(`${fieldName} must be a positive integer`);
  }
  if (typeof value === 'string' && /^\d+$/.test(value.trim())) {
    const parsed = Number(value.trim());
    if (Number.isSafeInteger(parsed) && parsed > 0) return parsed;
  }
  throw ApiError.badRequest(`${fieldName} must be a positive integer`);
};

const parseOptionalString = (value) => {
  if (value === undefined || value === null) return null;
  if (typeof value !== 'string') {
    throw ApiError.badRequest('Optional text fields must be strings');
  }
  const trimmed = value.trim();
  return trimmed.length > 0 ? trimmed : null;
};

const parseIsoDateOnly = (value, fieldName) => {
  if (typeof value !== 'string' || !value.trim()) {
    throw ApiError.badRequest(`${fieldName} is required`);
  }
  const raw = value.trim();
  const match = raw.match(/^(\d{4}-\d{2}-\d{2})(?:$|T)/);
  if (!match) {
    throw ApiError.badRequest(`${fieldName} must be a valid ISO date (YYYY-MM-DD)`);
  }
  const datePart = match[1];
  const parsed = new Date(`${datePart}T00:00:00.000Z`);
  if (Number.isNaN(parsed.getTime()) || parsed.toISOString().slice(0, 10) !== datePart) {
    throw ApiError.badRequest(`${fieldName} is not a valid calendar date`);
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

/**
 * Validates and normalizes POST /api/returns/sales payload.
 * Accepts both REST array `items` and Flutter `requestedQuantitiesMillisByLineId`.
 */
const validateCreateSalesReturn = (req, res, next) => {
  const body = req.body;
  if (!body || typeof body !== 'object' || Array.isArray(body)) {
    throw ApiError.badRequest('Request body must be a JSON object');
  }

  const rawInvoiceId = body.invoiceId !== undefined ? body.invoiceId : body.sourceDocumentId;
  const invoiceId = parsePositiveInt(rawInvoiceId, 'invoiceId');
  const returnDate = parseIsoDateOnly(body.returnDate, 'returnDate');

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
    if (typeof body.preferredSettlementMethod !== 'string') {
      throw ApiError.badRequest('preferredSettlementMethod must be a string');
    }
    const key = body.preferredSettlementMethod.trim();
    if (key.length > 0) {
      preferredSettlementMethod = SALES_SETTLEMENT_METHOD_MAP[key] || null;
      if (!preferredSettlementMethod) {
        throw ApiError.badRequest(
          `Unsupported preferredSettlementMethod "${key}" for sales return`
        );
      }
    }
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
      const rawLineId = entry.invoiceItemId !== undefined ? entry.invoiceItemId : entry.sourceLineId;
      const invoiceItemId = parsePositiveInt(rawLineId, `items[${idx}].invoiceItemId`);
      if (seenItemIds.has(invoiceItemId)) {
        throw ApiError.badRequest(`Duplicate invoiceItemId ${invoiceItemId} in items`);
      }
      seenItemIds.add(invoiceItemId);

      let millis;
      if (entry.requestedQuantityMillis !== undefined && entry.requestedQuantityMillis !== null) {
        millis = parsePositiveMillis(
          entry.requestedQuantityMillis,
          `items[${idx}].requestedQuantityMillis`
        );
      } else if (entry.requestedQuantity !== undefined && entry.requestedQuantity !== null) {
        millis = quantityToMillis(entry.requestedQuantity, `items[${idx}].requestedQuantity`);
      } else if (entry.quantity !== undefined && entry.quantity !== null) {
        millis = quantityToMillis(entry.quantity, `items[${idx}].quantity`);
      } else {
        throw ApiError.badRequest(`items[${idx}] must include requestedQuantity or requestedQuantityMillis`);
      }

      normalizedItems.push({
        invoiceItemId,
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
      throw ApiError.badRequest('requestedQuantitiesMillisByLineId must contain at least one entry');
    }
    for (const [rawLineId, rawMillis] of entries) {
      const invoiceItemId = parsePositiveInt(rawLineId, 'lineId');
      if (seenItemIds.has(invoiceItemId)) {
        throw ApiError.badRequest(`Duplicate invoiceItemId ${invoiceItemId}`);
      }
      seenItemIds.add(invoiceItemId);
      const millis = parsePositiveMillis(rawMillis, `requestedQuantitiesMillisByLineId[${rawLineId}]`);
      normalizedItems.push({
        invoiceItemId,
        requestedQuantityMillis: millis,
        requestedQuantity: millis / QUANTITY_SCALE_FACTOR,
      });
    }
  } else {
    throw ApiError.badRequest('items array (or requestedQuantitiesMillisByLineId map) is required');
  }

  req.validatedBody = {
    invoiceId,
    returnDate,
    reason,
    notes,
    preferredSettlementMethod,
    clientRequestId,
    items: normalizedItems,
  };
  next();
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

/**
 * Validates and normalizes POST /api/returns/sales/:returnId/approve payload.
 */
const validateApproveSalesReturn = (req, res, next) => {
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

/**
 * Validates and normalizes POST /api/returns/sales/:returnId/reject payload.
 */
const validateRejectSalesReturn = (req, res, next) => {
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

/**
 * Validates and normalizes POST /api/returns/sales/:returnId/cancel payload.
 */
const validateCancelSalesReturn = (req, res, next) => {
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

/**
 * Validates and normalizes POST /api/returns/sales/:returnId/receive payload.
 * Follows Flutter recordSalesReturnReceipt(returnId, reference?) contract.
 */
const validateReceiveSalesReturnStock = (req, res, next) => {
  const returnId = parsePositiveInt(req.params.returnId, 'returnId');

  const body = req.body === undefined ? {} : req.body;
  if (!body || typeof body !== 'object' || Array.isArray(body)) {
    throw ApiError.badRequest('Request body must be a JSON object');
  }

  const reference = parseOptionalString(body.reference);
  if (reference && reference.length > 200) {
    throw ApiError.badRequest('reference must not exceed 200 characters');
  }

  req.validatedParams = { returnId };
  req.validatedBody = { reference };
  next();
};

/**
 * Validates and normalizes POST /api/returns/sales/:returnId/settle payload.
 * Accepts `amount` (rupees) or `amountPaise` (integer paise).
 */
const validateSettleSalesReturn = (req, res, next) => {
  const returnId = parsePositiveInt(req.params.returnId, 'returnId');

  const body = req.body;
  if (!body || typeof body !== 'object' || Array.isArray(body)) {
    throw ApiError.badRequest('Request body must be a JSON object');
  }

  if (typeof body.method !== 'string' || !body.method.trim()) {
    throw ApiError.badRequest('method is required');
  }
  const rawMethod = body.method.trim();
  const method = SALES_SETTLEMENT_METHOD_MAP[rawMethod] || null;
  if (!method) {
    throw ApiError.badRequest(`Unsupported settlement method "${rawMethod}" for sales return`);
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

/**
 * Validates and normalizes POST /api/returns/sales/:returnId/complete payload.
 */
const validateCompleteSalesReturn = (req, res, next) => {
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

const ALLOWED_RETURN_STATUSES = new Set([
  'pending',
  'approved',
  'rejected',
  'cancelled',
  'completed',
]);

const ALLOWED_STOCK_STATUSES = new Set(['pending', 'completed', 'cancelled']);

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

/**
 * Validates and normalizes GET /api/returns/sales query parameters.
 */
const validateListSalesReturns = (req, res, next) => {
  const q = req.query || {};

  const search = parseOptionalString(q.search);
  if (search && search.length > 100) {
    throw ApiError.badRequest('search must not exceed 100 characters');
  }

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
    stockStatus = q.stockStatus.trim();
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

  let customerId = null;
  if (q.customerId !== undefined && q.customerId !== '') {
    customerId = parsePositiveInt(q.customerId, 'customerId');
  }

  let fromDate = null;
  if (q.fromDate !== undefined && q.fromDate !== '') {
    fromDate = parseIsoDateOnly(q.fromDate, 'fromDate');
  }

  let toDate = null;
  if (q.toDate !== undefined && q.toDate !== '') {
    toDate = parseIsoDateOnly(q.toDate, 'toDate');
  }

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
    customerId,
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

/**
 * Validates GET /api/returns/sales/:returnId path parameter.
 */
const validateGetSalesReturnById = (req, res, next) => {
  const returnId = parsePositiveInt(req.params.returnId, 'returnId');
  req.validatedParams = { returnId };
  next();
};

/**
 * Validates GET /api/returns/sales/eligible-invoices query parameters.
 */
const validateListEligibleInvoices = (req, res, next) => {
  const q = req.query || {};

  const search = parseOptionalString(q.search);
  if (search && search.length > 100) {
    throw ApiError.badRequest('search must not exceed 100 characters');
  }

  let customerId = null;
  if (q.customerId !== undefined && q.customerId !== '') {
    customerId = parsePositiveInt(q.customerId, 'customerId');
  }

  const dateFrom = q.dateFrom !== undefined && q.dateFrom !== '' ? parseIsoDateOnly(q.dateFrom, 'dateFrom') : null;
  const dateTo = q.dateTo !== undefined && q.dateTo !== '' ? parseIsoDateOnly(q.dateTo, 'dateTo') : null;
  if (dateFrom && dateTo && dateFrom > dateTo) {
    throw ApiError.badRequest('dateFrom cannot be after dateTo');
  }

  const status = parseOptionalString(q.status);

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

  req.validatedQuery = {
    search,
    customerId,
    ...(dateFrom ? { dateFrom } : {}),
    ...(dateTo ? { dateTo } : {}),
    ...(status ? { status } : {}),
    page,
    limit,
  };
  next();
};

module.exports = {
  QUANTITY_SCALE_FACTOR,
  validateCreateSalesReturn,
  validateApproveSalesReturn,
  validateRejectSalesReturn,
  validateCancelSalesReturn,
  validateReceiveSalesReturnStock,
  validateSettleSalesReturn,
  validateCompleteSalesReturn,
  validateListSalesReturns,
  validateGetSalesReturnById,
  validateListEligibleInvoices,
};
