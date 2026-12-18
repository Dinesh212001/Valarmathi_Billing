const db = require('../../config/db');
const ApiError = require('../../utils/ApiError');
const repository = require('./returns.repository');
const { QUANTITY_SCALE_FACTOR } = require('./returns.validation');
const {
  getDummyEligibleSalesInvoices,
} = require('./providers/dummyInvoice.provider');

const round2 = (value) => Math.round((Number(value) + Number.EPSILON) * 100) / 100;
const toPaise = (value) => Math.round((Number(value) + Number.EPSILON) * 100);
const fromPaise = (paise) => paise / 100;

/**
 * Calculates proportional taxable, CGST/SGST/IGST, and line total for a quantity
 * from an original invoice item, using integer paise arithmetic.
 */
const calculateLineFinancials = (orig, supplyType, qty) => {
  if (qty <= 0) {
    return { lineTaxable: 0, cgst: 0, sgst: 0, igst: 0, lineGst: 0, lineTotal: 0 };
  }
  const origQty = Number(orig.quantity);
  const taxablePaise = Math.round((toPaise(orig.taxable_value) / origQty) * qty);

  let cgstPaise = 0;
  let sgstPaise = 0;
  let igstPaise = 0;

  if (supplyType === 'intra_state') {
    const origCgstPaise = toPaise(orig.cgst_amount);
    const origSgstPaise = toPaise(orig.sgst_amount);
    const totalIntraPaise = Math.round(((origCgstPaise + origSgstPaise) / origQty) * qty);
    cgstPaise = Math.round((origCgstPaise / origQty) * qty);
    sgstPaise = Math.max(0, totalIntraPaise - cgstPaise);
  } else if (supplyType === 'inter_state') {
    igstPaise = Math.round((toPaise(orig.igst_amount) / origQty) * qty);
  } else {
    const origGstPaise =
      toPaise(orig.cgst_amount) + toPaise(orig.sgst_amount) + toPaise(orig.igst_amount);
    igstPaise = Math.round((origGstPaise / origQty) * qty);
  }

  const gstPaise = cgstPaise + sgstPaise + igstPaise;
  return {
    lineTaxable: fromPaise(taxablePaise),
    cgst: fromPaise(cgstPaise),
    sgst: fromPaise(sgstPaise),
    igst: fromPaise(igstPaise),
    lineGst: fromPaise(gstPaise),
    lineTotal: fromPaise(taxablePaise + gstPaise),
  };
};

/**
 * Calculates line financials for approval, reconciling the final remaining quantity
 * against (original invoice item - previously approved/completed returns) to prevent
 * multi-partial-return rounding drift.
 */
const calculateReconciledLineFinancials = ({
  orig,
  supplyType,
  approvedQty,
  approvedQtyMillis,
  previousApprovedRows,
}) => {
  if (approvedQtyMillis <= 0) {
    return { lineTaxable: 0, cgst: 0, sgst: 0, igst: 0, lineGst: 0, lineTotal: 0 };
  }

  const origQtyMillis = toMillis(orig.quantity);
  let prevApprovedMillis = 0;
  let prevTaxablePaise = 0;
  let prevCgstPaise = 0;
  let prevSgstPaise = 0;
  let prevIgstPaise = 0;

  for (const prev of previousApprovedRows || []) {
    prevApprovedMillis += toMillis(prev.approvedQuantity);
    const prevCalc = calculateLineFinancials(orig, supplyType, prev.approvedQuantity);
    prevTaxablePaise += toPaise(prevCalc.lineTaxable);
    prevCgstPaise += toPaise(prevCalc.cgst);
    prevSgstPaise += toPaise(prevCalc.sgst);
    prevIgstPaise += toPaise(prevCalc.igst);
  }

  // Reconcile when this approval consumes the final remaining quantity of the original line
  if (prevApprovedMillis + approvedQtyMillis === origQtyMillis) {
    const taxablePaise = Math.max(0, toPaise(orig.taxable_value) - prevTaxablePaise);
    const cgstPaise =
      supplyType === 'intra_state' ? Math.max(0, toPaise(orig.cgst_amount) - prevCgstPaise) : 0;
    const sgstPaise =
      supplyType === 'intra_state' ? Math.max(0, toPaise(orig.sgst_amount) - prevSgstPaise) : 0;
    const igstPaise =
      supplyType === 'inter_state' ? Math.max(0, toPaise(orig.igst_amount) - prevIgstPaise) : 0;
    const gstPaise = cgstPaise + sgstPaise + igstPaise;

    return {
      lineTaxable: fromPaise(taxablePaise),
      cgst: fromPaise(cgstPaise),
      sgst: fromPaise(sgstPaise),
      igst: fromPaise(igstPaise),
      lineGst: fromPaise(gstPaise),
      lineTotal: fromPaise(taxablePaise + gstPaise),
    };
  }

  return calculateLineFinancials(orig, supplyType, approvedQty);
};

const DB_TO_FLUTTER_SETTLEMENT_METHOD = {
  cash: 'cash',
  bank_transfer: 'bankTransfer',
  credit_note: 'creditNote',
  refund_received: 'refundReceived',
  supplier_credit_note: 'supplierCreditNote',
  debit_adjustment: 'debitAdjustment',
  adjust_next_purchase: 'adjustNextPurchase',
};

const DB_TO_FLUTTER_STOCK_STATUS = {
  pending: 'pending',
  ready: 'readyForDispatch',
  completed: 'completed',
  cancelled: 'cancelled',
};

const DB_TO_FLUTTER_HISTORY_EVENT = {
  created: 'created',
  approved: 'approved',
  rejected: 'rejected',
  cancelled: 'cancelled',
  prepared_for_dispatch: 'preparedForDispatch',
  stock_updated: 'stockUpdated',
  settlement_recorded: 'settlementRecorded',
  completed: 'completed',
};

const getFiscalYear = (isoDate) => {
  const year = Number(isoDate.slice(0, 4));
  const month = Number(isoDate.slice(5, 7));
  const startYear = month >= 4 ? year : year - 1;
  const endShort = String((startYear + 1) % 100).padStart(2, '0');
  return `${startYear}-${endShort}`;
};

const toMillis = (qty) => Math.round(Number(qty) * QUANTITY_SCALE_FACTOR);

const toIsoTimestamp = (value) => {
  if (!value) return null;
  if (value instanceof Date) return value.toISOString();
  return new Date(value).toISOString();
};

const toIsoDateTimestamp = (value) => {
  if (!value) return null;
  if (value instanceof Date) return value.toISOString();
  const str = String(value);
  return /^\d{4}-\d{2}-\d{2}$/.test(str) ? `${str}T00:00:00.000Z` : new Date(str).toISOString();
};

const normalizeCanonicalPayload = ({
  invoiceId,
  returnDate,
  reason,
  notes,
  preferredSettlementMethod,
  items,
}) =>
  JSON.stringify({
    invoiceId: Number(invoiceId),
    returnDate: String(returnDate).slice(0, 10),
    reason: reason || '',
    notes: notes || null,
    preferredSettlementMethod: preferredSettlementMethod || null,
    items: [...items]
      .map((i) => ({
        invoiceItemId: Number(i.invoiceItemId),
        requestedQuantityMillis: Number(i.requestedQuantityMillis),
      }))
      .sort((a, b) => a.invoiceItemId - b.invoiceItemId),
  });

const existingRecordMatchesPayload = (record, payload) => {
  const existingCanonical = normalizeCanonicalPayload({
    invoiceId: record.header.invoice_id,
    returnDate: record.header.return_date,
    reason: record.header.reason,
    notes: record.header.notes,
    preferredSettlementMethod: record.header.preferred_settlement_method,
    items: record.items.map((item) => ({
      invoiceItemId: item.invoice_item_id,
      requestedQuantityMillis: toMillis(item.requested_quantity),
    })),
  });
  return existingCanonical === normalizeCanonicalPayload(payload);
};

const formatSettlementRecord = (row) => ({
  settlementId: String(row.id),
  returnId: String(row.sales_return_id),
  returnType: 'sales',
  method: DB_TO_FLUTTER_SETTLEMENT_METHOD[row.method] || row.method,
  amountPaise: toPaise(row.amount),
  amount: Number(row.amount),
  referenceNumber: row.reference_number || null,
  settledAt: toIsoTimestamp(row.settled_at),
  createdAt: toIsoTimestamp(row.created_at),
  recordedBy: row.recorded_by_name || null,
  notes: row.notes || null,
  clientRequestId: row.client_request_id || null,
});

const settlementMatchesPayload = (existing, salesReturnId, payload) =>
  existing.return_type === 'sales' &&
  Number(existing.sales_return_id) === Number(salesReturnId) &&
  existing.method === payload.method &&
  toPaise(existing.amount) === payload.amountPaise &&
  (existing.reference_number || null) === payload.referenceNumber &&
  (existing.notes || null) === payload.notes;

const formatSalesReturnItem = (item) => {
  const invQty = Number(item.invoice_item_quantity || 0);
  const invLineTotal = Number(item.invoice_item_line_total || 0);
  const unitPricePaise =
    invQty > 0
      ? Math.round((invLineTotal / invQty) * 100)
      : Math.round((Number(item.line_total) / Number(item.requested_quantity)) * 100);

  return {
    returnItemId: String(item.id),
    sourceLineId: String(item.invoice_item_id),
    productId: String(item.product_id),
    productCode: item.product_code || null,
    productName: item.product_name,
    unit: item.unit || null,
    unitPricePaise,
    rate: Number(item.rate),
    gstRate: Number(item.gst_rate),
    lineTotal: Number(item.line_total),
    requestedQuantityMillis: toMillis(item.requested_quantity),
    approvedQuantityMillis: toMillis(item.approved_quantity),
    resalableQuantityMillis: toMillis(item.resalable_quantity),
    damagedQuantityMillis: toMillis(item.damaged_quantity),
    quantityScaleFactor: QUANTITY_SCALE_FACTOR,
    isConditionInspected: Boolean(item.is_condition_inspected),
    inspectionNotes: item.inspection_notes || null,
  };
};

const formatSalesReturnRecord = ({ header, items, history, settlements = [] }) => {
  const settledPaise = settlements.reduce((sum, s) => sum + toPaise(s.amount), 0);
  const totalPaise = toPaise(header.total_amount);
  const outstandingPaise = Math.max(0, totalPaise - settledPaise);
  return {
  returnId: String(header.id),
  returnNumber: header.return_no,
  returnType: 'sales',
  sourceDocumentId: String(header.invoice_id),
  sourceDocumentNumber: header.invoice_no,
  branchId: String(header.business_account_id),
  branchName: header.branch_name,
  partyId: String(header.party_id),
  partyName: header.party_name,
  partyPhone: header.party_phone || null,
  returnDate: toIsoDateTimestamp(header.return_date),
  reason: header.reason || '',
  notes: header.notes || null,
  preferredSettlementMethod: header.preferred_settlement_method
    ? DB_TO_FLUTTER_SETTLEMENT_METHOD[header.preferred_settlement_method] || header.preferred_settlement_method
    : null,
  status: header.status,
  approvalStatus: header.approval_status,
  stockMovementStatus: DB_TO_FLUTTER_STOCK_STATUS[header.stock_status] || header.stock_status,
  settlementStatus: header.settlement_status,
  items: items.map(formatSalesReturnItem),
  history: history.map((entry) => ({
    entryId: String(entry.id),
    eventType: DB_TO_FLUTTER_HISTORY_EVENT[entry.event_type] || entry.event_type,
    timestamp: toIsoTimestamp(entry.occurred_at),
    actor: entry.actor_name,
    note: entry.note || null,
  })),
  createdAt: toIsoTimestamp(header.created_at),
  updatedAt: toIsoTimestamp(header.updated_at),
  approvedAt: toIsoTimestamp(header.approved_at),
  rejectedAt: toIsoTimestamp(header.rejected_at),
  cancelledAt: toIsoTimestamp(header.cancelled_at),
  completedAt: toIsoTimestamp(header.completed_at),
  createdBy: header.created_by_name || null,
  approvedBy: header.approved_by_name || null,
  rejectedBy: header.rejected_by_name || null,
  rejectionReason: header.rejection_reason || null,
  cancelledBy: header.cancelled_by_name || null,
  cancellationReason: header.cancel_reason || null,
  receivedBy: header.received_by_name || null,
  receivedAt: toIsoTimestamp(header.received_at),
  receiptReference: header.receipt_reference || null,
  clientRequestId: header.client_request_id || null,
  taxableValue: Number(header.taxable_value),
  gstAmount: Number(header.gst_amount),
  totalAmount: Number(header.total_amount),
  settledAmount: fromPaise(settledPaise),
  outstandingAmount: fromPaise(outstandingPaise),
  outstandingAmountPaise: outstandingPaise,
  settlements: settlements.map(formatSettlementRecord),
};
};

const formatSalesReturnSummary = (row) => ({
  returnId: String(row.id),
  returnNumber: row.return_no,
  returnType: 'sales',
  sourceDocumentId: String(row.invoice_id),
  sourceDocumentNumber: row.invoice_no,
  branchId: String(row.business_account_id),
  branchName: row.branch_name,
  partyId: String(row.party_id),
  partyName: row.party_name,
  partyPhone: row.party_phone || null,
  returnDate: toIsoDateTimestamp(row.return_date),
  reason: row.reason || '',
  status: row.status,
  approvalStatus: row.approval_status,
  stockMovementStatus: DB_TO_FLUTTER_STOCK_STATUS[row.stock_status] || row.stock_status,
  settlementStatus: row.settlement_status,
  itemCount: Number(row.item_count || 0),
  totalRequestedQuantityMillis: toMillis(row.total_requested_qty || 0),
  totalApprovedQuantityMillis: toMillis(row.total_approved_qty || 0),
  taxableValue: Number(row.taxable_value),
  gstAmount: Number(row.gst_amount),
  totalAmount: Number(row.total_amount),
  createdAt: toIsoTimestamp(row.created_at),
  updatedAt: toIsoTimestamp(row.updated_at),
  approvedAt: toIsoTimestamp(row.approved_at),
  rejectedAt: toIsoTimestamp(row.rejected_at),
  cancelledAt: toIsoTimestamp(row.cancelled_at),
  completedAt: toIsoTimestamp(row.completed_at),
  createdBy: row.created_by_name || null,
});

exports.list = async ({ accountIds }) => repository.listCombined(accountIds);

/**
 * Factory for Sales Return Creation service (supports dependency injection in tests).
 */
const createSalesReturnService = ({ pool = db.pool, repo = repository } = {}) => {
  const createSalesReturn = async ({ user, accountIds, ipAddress, payload }) => {
    const client = await pool.connect();
    try {
      await client.query('BEGIN');

      if (payload.clientRequestId) {
        const existing = await repo.findSalesReturnByClientRequestId(
          client,
          payload.clientRequestId
        );
        if (existing) {
          if (!existingRecordMatchesPayload(existing, payload)) {
            throw ApiError.conflict(
              `Idempotency conflict: clientRequestId "${payload.clientRequestId}" was already used with a different payload`
            );
          }
          await client.query('COMMIT');
          return {
            returnRecord: formatSalesReturnRecord(existing),
            idempotentReplay: true,
          };
        }
      }

      const invoice = await repo.lockInvoiceForReturn(client, payload.invoiceId);
      if (!invoice) {
        throw ApiError.notFound(`Invoice ${payload.invoiceId} not found`);
      }

      if (!accountIds.includes(Number(invoice.business_account_id))) {
        throw ApiError.forbidden('You do not have access to this invoice account');
      }

      if (!user.isOwner) {
        const allowedAccount = await repo.hasBusinessAccountAccess(
          client,
          user.id,
          invoice.business_account_id
        );
        if (!allowedAccount) {
          throw ApiError.forbidden('You do not have access to this business account');
        }
      }

      if (invoice.status !== 'issued') {
        throw ApiError.badRequest(
          `Invoice ${invoice.invoice_no} cannot accept returns because status is "${invoice.status}"`
        );
      }

      const invoiceDate = String(invoice.invoice_date).slice(0, 10);
      if (payload.returnDate < invoiceDate) {
        throw ApiError.badRequest(
          `Return date (${payload.returnDate}) cannot be earlier than invoice date (${invoiceDate})`
        );
      }

      const requestedIds = payload.items.map((i) => i.invoiceItemId);
      const lockedItems = await repo.lockInvoiceItems(client, invoice.id, requestedIds);
      const lockedById = new Map(lockedItems.map((row) => [Number(row.id), row]));

      for (const reqItem of payload.items) {
        const orig = lockedById.get(reqItem.invoiceItemId);
        if (!orig) {
          throw ApiError.badRequest(
            `Invoice item ${reqItem.invoiceItemId} does not belong to invoice ${invoice.invoice_no}`
          );
        }
        if (!orig.product_id) {
          throw ApiError.badRequest(
            `Invoice item ${reqItem.invoiceItemId} is not linked to a product`
          );
        }
      }

      const reservedMap = await repo.getReservedQuantitiesByInvoiceItemIds(client, requestedIds);

      let headerTaxable = 0;
      let headerGst = 0;
      const computedItems = [];

      for (const reqItem of payload.items) {
        const orig = lockedById.get(reqItem.invoiceItemId);
        const origQtyMillis = toMillis(orig.quantity);
        const reservedMillis = toMillis(reservedMap.get(reqItem.invoiceItemId) || 0);
        const eligibleMillis = origQtyMillis - reservedMillis;

        if (reqItem.requestedQuantityMillis > eligibleMillis) {
          throw ApiError.conflict(
            `Requested quantity (${reqItem.requestedQuantity}) for ${orig.product_name || orig.description} exceeds eligible quantity (${eligibleMillis / QUANTITY_SCALE_FACTOR})`
          );
        }

        const { lineTaxable, lineGst, lineTotal } = calculateLineFinancials(
          orig,
          invoice.supply_type,
          reqItem.requestedQuantity
        );
        headerTaxable = round2(headerTaxable + lineTaxable);
        headerGst = round2(headerGst + lineGst);

        computedItems.push({
          invoiceItemId: reqItem.invoiceItemId,
          productId: Number(orig.product_id),
          requestedQuantity: reqItem.requestedQuantity,
          rate: Number(orig.rate),
          gstRate: Number(orig.gst_rate),
          lineTotal,
        });
      }

      const headerTotal = round2(headerTaxable + headerGst);
      const fiscalYear = getFiscalYear(payload.returnDate);
      const docNum = await repo.nextDocumentNumber(
        client,
        invoice.business_account_id,
        'sales_return',
        fiscalYear
      );

      const salesReturnId = await repo.insertSalesReturn(client, {
        businessAccountId: Number(invoice.business_account_id),
        branchId: Number(invoice.business_account_id),
        sequenceId: Number(docNum.out_sequence_id),
        seqNo: Number(docNum.out_seq_no),
        returnNo: docNum.out_doc_no,
        fiscalYear,
        invoiceId: Number(invoice.id),
        partyId: Number(invoice.party_id),
        returnDate: payload.returnDate,
        reason: payload.reason,
        notes: payload.notes,
        preferredSettlementMethod: payload.preferredSettlementMethod,
        taxableValue: headerTaxable,
        gstAmount: headerGst,
        totalAmount: headerTotal,
        clientRequestId: payload.clientRequestId,
        createdBy: user.id,
      });

      await repo.insertSalesReturnItems(client, salesReturnId, computedItems);

      await repo.insertReturnHistory(client, {
        salesReturnId,
        eventType: 'created',
        actorId: user.id,
        actorName: user.fullName,
        note: payload.reason,
      });

      await repo.insertAuditLog(client, {
        userId: user.id,
        branchId: Number(invoice.business_account_id),
        action: 'create',
        entityType: 'sales_return',
        entityId: salesReturnId,
        newData: {
          returnNo: docNum.out_doc_no,
          invoiceId: Number(invoice.id),
          invoiceNo: invoice.invoice_no,
          totalAmount: headerTotal,
          itemCount: computedItems.length,
        },
        ipAddress,
      });

      const created = await repo.findSalesReturnById(client, salesReturnId);
      await client.query('COMMIT');

      return {
        returnRecord: formatSalesReturnRecord(created),
        idempotentReplay: false,
      };
    } catch (err) {
      try {
        await client.query('ROLLBACK');
      } catch (_) {
        // ignore rollback error
      }

      if (
        err &&
        err.code === '23505' &&
        payload.clientRequestId &&
        String(err.constraint || '').includes('client_request')
      ) {
        const existing = await repo.findSalesReturnByClientRequestId(
          pool,
          payload.clientRequestId
        );
        if (existing) {
          if (!existingRecordMatchesPayload(existing, payload)) {
            throw ApiError.conflict(
              `Idempotency conflict: clientRequestId "${payload.clientRequestId}" was already used with a different payload`
            );
          }
          return {
            returnRecord: formatSalesReturnRecord(existing),
            idempotentReplay: true,
          };
        }
      }
      throw err;
    } finally {
      client.release();
    }
  };

  const approveSalesReturn = async ({ user, accountIds, ipAddress, returnId, payload }) => {
    const client = await pool.connect();
    try {
      await client.query('BEGIN');

      const sr = await repo.lockSalesReturnForApproval(client, returnId);
      if (!sr) {
        throw ApiError.notFound(`Sales return ${returnId} not found`);
      }

      if (!accountIds.includes(Number(sr.business_account_id))) {
        throw ApiError.forbidden('You do not have access to this sales return account');
      }

      if (!user.isOwner) {
        const allowedAccount = await repo.hasBusinessAccountAccess(
          client,
          user.id,
          sr.business_account_id
        );
        if (!allowedAccount) {
          throw ApiError.forbidden('You do not have access to this business account');
        }
      }

      if (sr.status !== 'pending') {
        throw ApiError.conflict(
          `Sales return ${sr.return_no} cannot be approved because status is "${sr.status}"`
        );
      }

      const existingItems = await repo.lockSalesReturnItems(client, sr.id);
      if (payload.items.length !== existingItems.length) {
        throw ApiError.badRequest(
          `Approval items must include all ${existingItems.length} return lines`
        );
      }

      const existingById = new Map(existingItems.map((item) => [Number(item.id), item]));
      for (const submitted of payload.items) {
        if (!existingById.has(submitted.returnItemId)) {
          throw ApiError.badRequest(
            `Unknown returnItemId ${submitted.returnItemId} for sales return ${sr.return_no}`
          );
        }
      }

      let totalApprovedMillis = 0;
      for (const submitted of payload.items) {
        const origReturnItem = existingById.get(submitted.returnItemId);
        const requestedMillis = toMillis(origReturnItem.requested_quantity);

        if (submitted.approvedQuantityMillis > requestedMillis) {
          throw ApiError.badRequest(
            `Approved quantity (${submitted.approvedQuantity}) for ${origReturnItem.product_name} exceeds requested quantity (${requestedMillis / QUANTITY_SCALE_FACTOR})`
          );
        }

        if (submitted.approvedQuantityMillis > 0) {
          if (!submitted.isConditionInspected) {
            throw ApiError.badRequest(
              `Condition inspection is required for approved item ${origReturnItem.product_name} (${submitted.returnItemId})`
            );
          }
          if (
            submitted.resalableQuantityMillis + submitted.damagedQuantityMillis !==
            submitted.approvedQuantityMillis
          ) {
            throw ApiError.badRequest(
              `Resalable (${submitted.resalableQuantity}) + damaged (${submitted.damagedQuantity}) must equal approved quantity (${submitted.approvedQuantity}) for ${origReturnItem.product_name}`
            );
          }
        } else {
          if (
            submitted.resalableQuantityMillis !== 0 ||
            submitted.damagedQuantityMillis !== 0 ||
            submitted.isConditionInspected
          ) {
            throw ApiError.badRequest(
              `Zero-approved item ${origReturnItem.product_name} (${submitted.returnItemId}) must have zero resalable/damaged quantities and isConditionInspected = false`
            );
          }
        }

        totalApprovedMillis += submitted.approvedQuantityMillis;
      }

      if (totalApprovedMillis <= 0) {
        throw ApiError.badRequest(
          'Total approved quantity must be greater than zero. Reject the return instead.'
        );
      }

      const invoice = await repo.lockInvoiceForReturn(client, sr.invoice_id);
      const invoiceItemIds = existingItems.map((i) => Number(i.invoice_item_id));
      const lockedInvoiceItems = await repo.lockInvoiceItems(client, sr.invoice_id, invoiceItemIds);
      const invoiceItemById = new Map(lockedInvoiceItems.map((row) => [Number(row.id), row]));
      const reservedMap = await repo.getReservedQuantitiesByInvoiceItemIds(
        client,
        invoiceItemIds,
        sr.id
      );
      const approvedHistoryMap = repo.getApprovedReturnItemsByInvoiceItemIds
        ? await repo.getApprovedReturnItemsByInvoiceItemIds(client, invoiceItemIds, sr.id)
        : new Map();

      let headerTaxablePaise = 0;
      let headerGstPaise = 0;
      const itemUpdates = [];

      for (const submitted of payload.items) {
        const origReturnItem = existingById.get(submitted.returnItemId);
        const origInvoiceItem = invoiceItemById.get(Number(origReturnItem.invoice_item_id));
        const origQtyMillis = toMillis(origInvoiceItem.quantity);
        const reservedMillis = toMillis(reservedMap.get(Number(origReturnItem.invoice_item_id)) || 0);
        const eligibleMillis = origQtyMillis - reservedMillis;

        if (submitted.approvedQuantityMillis > eligibleMillis) {
          throw ApiError.conflict(
            `Approved quantity (${submitted.approvedQuantity}) for ${origReturnItem.product_name} exceeds eligible invoice quantity (${eligibleMillis / QUANTITY_SCALE_FACTOR})`
          );
        }

        const { lineTaxable, lineGst, lineTotal } = calculateReconciledLineFinancials({
          orig: origInvoiceItem,
          supplyType: invoice.supply_type,
          approvedQty: submitted.approvedQuantity,
          approvedQtyMillis: submitted.approvedQuantityMillis,
          previousApprovedRows:
            approvedHistoryMap.get(Number(origReturnItem.invoice_item_id)) || [],
        });
        headerTaxablePaise += toPaise(lineTaxable);
        headerGstPaise += toPaise(lineGst);

        itemUpdates.push({
          ...submitted,
          lineTotal,
        });
      }

      const headerTaxable = fromPaise(headerTaxablePaise);
      const headerGst = fromPaise(headerGstPaise);
      const headerTotal = fromPaise(headerTaxablePaise + headerGstPaise);

      for (const itemUpdate of itemUpdates) {
        await repo.updateSalesReturnItemApproval(client, itemUpdate);
      }

      await repo.updateSalesReturnApproval(client, {
        salesReturnId: sr.id,
        approvedBy: user.id,
        notes: payload.notes,
        taxableValue: headerTaxable,
        gstAmount: headerGst,
        totalAmount: headerTotal,
      });

      await repo.insertReturnHistory(client, {
        salesReturnId: sr.id,
        eventType: 'approved',
        actorId: user.id,
        actorName: user.fullName,
        note: payload.notes || 'Sales return approved',
      });

      await repo.insertAuditLog(client, {
        userId: user.id,
        branchId: Number(sr.business_account_id),
        action: 'approve',
        entityType: 'sales_return',
        entityId: sr.id,
        newData: {
          returnNo: sr.return_no,
          previousStatus: sr.status,
          newStatus: 'approved',
          previousTotalAmount: Number(sr.total_amount),
          approvedTotalAmount: headerTotal,
        },
        ipAddress,
      });

      const updated = await repo.findSalesReturnById(client, sr.id);
      await client.query('COMMIT');

      return formatSalesReturnRecord(updated);
    } catch (err) {
      try {
        await client.query('ROLLBACK');
      } catch (_) {
        // ignore rollback error
      }
      throw err;
    } finally {
      client.release();
    }
  };

  const rejectSalesReturn = async ({ user, accountIds, ipAddress, returnId, payload }) => {
    const client = await pool.connect();
    try {
      await client.query('BEGIN');

      const sr = await repo.lockSalesReturnForApproval(client, returnId);
      if (!sr) {
        throw ApiError.notFound(`Sales return ${returnId} not found`);
      }

      if (!accountIds.includes(Number(sr.business_account_id))) {
        throw ApiError.forbidden('You do not have access to this sales return account');
      }

      if (!user.isOwner) {
        const allowedAccount = await repo.hasBusinessAccountAccess(
          client,
          user.id,
          sr.business_account_id
        );
        if (!allowedAccount) {
          throw ApiError.forbidden('You do not have access to this business account');
        }
      }

      if (sr.status !== 'pending') {
        throw ApiError.conflict(
          `Sales return ${sr.return_no} cannot be rejected because status is "${sr.status}"`
        );
      }

      await repo.lockSalesReturnItems(client, sr.id);

      await repo.updateSalesReturnRejection(client, {
        salesReturnId: sr.id,
        rejectedBy: user.id,
        rejectionReason: payload.rejectionReason,
      });

      await repo.insertReturnHistory(client, {
        salesReturnId: sr.id,
        eventType: 'rejected',
        actorId: user.id,
        actorName: user.fullName,
        note: payload.rejectionReason,
      });

      await repo.insertAuditLog(client, {
        userId: user.id,
        branchId: Number(sr.business_account_id),
        action: 'reject',
        entityType: 'sales_return',
        entityId: sr.id,
        oldData: {
          status: sr.status,
          approvalStatus: sr.approval_status,
          stockStatus: sr.stock_status,
          settlementStatus: sr.settlement_status,
        },
        newData: {
          returnNo: sr.return_no,
          status: 'rejected',
          approvalStatus: 'rejected',
          stockStatus: 'cancelled',
          settlementStatus: 'cancelled',
          rejectionReason: payload.rejectionReason,
        },
        ipAddress,
      });

      const updated = await repo.findSalesReturnById(client, sr.id);
      await client.query('COMMIT');

      return formatSalesReturnRecord(updated);
    } catch (err) {
      try {
        await client.query('ROLLBACK');
      } catch (_) {
        // ignore rollback error
      }
      throw err;
    } finally {
      client.release();
    }
  };

  const cancelSalesReturn = async ({ user, accountIds, ipAddress, returnId, payload }) => {
    const client = await pool.connect();
    try {
      await client.query('BEGIN');

      const sr = await repo.lockSalesReturnForApproval(client, returnId);
      if (!sr) {
        throw ApiError.notFound(`Sales return ${returnId} not found`);
      }

      if (!accountIds.includes(Number(sr.business_account_id))) {
        throw ApiError.forbidden('You do not have access to this sales return account');
      }

      if (!user.isOwner) {
        const allowedAccount = await repo.hasBusinessAccountAccess(
          client,
          user.id,
          sr.business_account_id
        );
        if (!allowedAccount) {
          throw ApiError.forbidden('You do not have access to this business account');
        }
      }

      if (sr.status !== 'pending' && sr.status !== 'approved') {
        throw ApiError.conflict(
          `Sales return ${sr.return_no} cannot be cancelled from status "${sr.status}"`
        );
      }

      await repo.lockSalesReturnItems(client, sr.id);

      const hasStockMovements = repo.hasSalesReturnStockMovements
        ? await repo.hasSalesReturnStockMovements(client, sr.id)
        : false;
      if (sr.stock_status === 'completed' || hasStockMovements) {
        throw ApiError.conflict(
          `Sales return ${sr.return_no} cannot be cancelled after physical stock movement has been completed`
        );
      }

      const hasSettlements = repo.hasSalesReturnSettlements
        ? await repo.hasSalesReturnSettlements(client, sr.id)
        : false;
      if (sr.settlement_status !== 'pending' || hasSettlements) {
        throw ApiError.conflict(
          `Sales return ${sr.return_no} cannot be cancelled after financial settlement transactions have been recorded`
        );
      }

      await repo.updateSalesReturnCancellation(client, {
        salesReturnId: sr.id,
        cancelledBy: user.id,
        cancellationReason: payload.cancellationReason,
      });

      await repo.insertReturnHistory(client, {
        salesReturnId: sr.id,
        eventType: 'cancelled',
        actorId: user.id,
        actorName: user.fullName,
        note: payload.cancellationReason,
      });

      await repo.insertAuditLog(client, {
        userId: user.id,
        branchId: Number(sr.business_account_id),
        action: 'cancel',
        entityType: 'sales_return',
        entityId: sr.id,
        oldData: {
          status: sr.status,
          approvalStatus: sr.approval_status,
          stockStatus: sr.stock_status,
          settlementStatus: sr.settlement_status,
        },
        newData: {
          returnNo: sr.return_no,
          status: 'cancelled',
          approvalStatus: 'cancelled',
          stockStatus: 'cancelled',
          settlementStatus: 'cancelled',
          cancellationReason: payload.cancellationReason,
        },
        ipAddress,
      });

      const updated = await repo.findSalesReturnById(client, sr.id);
      await client.query('COMMIT');

      return formatSalesReturnRecord(updated);
    } catch (err) {
      try {
        await client.query('ROLLBACK');
      } catch (_) {
        // ignore rollback error
      }
      throw err;
    } finally {
      client.release();
    }
  };

  const receiveSalesReturnStock = async ({ user, accountIds, ipAddress, returnId, payload }) => {
    const client = await pool.connect();
    try {
      await client.query('BEGIN');

      const sr = await repo.lockSalesReturnForApproval(client, returnId);
      if (!sr) {
        throw ApiError.notFound(`Sales return ${returnId} not found`);
      }

      if (!accountIds.includes(Number(sr.business_account_id))) {
        throw ApiError.forbidden('You do not have access to this sales return account');
      }

      if (!user.isOwner) {
        const allowedAccount = await repo.hasBusinessAccountAccess(
          client,
          user.id,
          sr.business_account_id
        );
        if (!allowedAccount) {
          throw ApiError.forbidden('You do not have access to this business account');
        }
      }

      if (sr.status !== 'approved') {
        throw ApiError.conflict(
          `Sales return ${sr.return_no} must be approved before receiving stock (current status: "${sr.status}")`
        );
      }

      const existingMovements = repo.hasSalesReturnStockMovements
        ? await repo.hasSalesReturnStockMovements(client, sr.id)
        : false;
      if (sr.stock_status !== 'pending' || existingMovements) {
        throw ApiError.conflict(
          `Physical stock movement for sales return ${sr.return_no} has already been recorded`
        );
      }

      const items = await repo.lockSalesReturnItems(client, sr.id);
      const movementsToPost = [];

      for (const item of items) {
        const approvedMillis = toMillis(item.approved_quantity);
        if (approvedMillis <= 0) continue;

        if (!item.is_condition_inspected) {
          throw ApiError.conflict(
            `Return item ${item.product_name} has not completed condition inspection`
          );
        }

        const resalableMillis = toMillis(item.resalable_quantity);
        const damagedMillis = toMillis(item.damaged_quantity);
        if (resalableMillis + damagedMillis !== approvedMillis) {
          throw ApiError.conflict(
            `Return item ${item.product_name} condition split does not match approved quantity`
          );
        }

        if (resalableMillis > 0) {
          movementsToPost.push({
            branchId: Number(sr.business_account_id),
            businessAccountId: Number(sr.business_account_id),
            productId: Number(item.product_id),
            movementType: 'sales_return_in',
            quantity: resalableMillis / QUANTITY_SCALE_FACTOR,
            condition: 'resalable',
            refType: 'sales_return',
            refId: sr.id,
            salesReturnItemId: Number(item.id),
            notes: payload.reference || `Sales return ${sr.return_no} receipt (resalable)`,
            createdBy: user.id,
          });
        }

        if (damagedMillis > 0) {
          movementsToPost.push({
            branchId: Number(sr.business_account_id),
            productId: Number(item.product_id),
            movementType: 'sales_return_in',
            quantity: damagedMillis / QUANTITY_SCALE_FACTOR,
            condition: 'damaged',
            refType: 'sales_return',
            refId: sr.id,
            salesReturnItemId: Number(item.id),
            notes: payload.reference || `Sales return ${sr.return_no} receipt (damaged)`,
            createdBy: user.id,
          });
        }
      }

      if (movementsToPost.length === 0) {
        throw ApiError.conflict(
          `No positive approved quantities found to receive for ${sr.return_no}`
        );
      }

      for (const movement of movementsToPost) {
        await repo.insertStockMovement(client, movement);
      }

      await repo.updateSalesReturnStockReceipt(client, {
        salesReturnId: sr.id,
        receivedBy: user.id,
        reference: payload.reference,
      });

      await repo.insertReturnHistory(client, {
        salesReturnId: sr.id,
        eventType: 'stock_updated',
        actorId: user.id,
        actorName: user.fullName,
        note: payload.reference || 'Physical return receipt recorded',
      });

      await repo.insertAuditLog(client, {
        userId: user.id,
        branchId: Number(sr.business_account_id),
        action: 'receive_stock',
        entityType: 'sales_return',
        entityId: sr.id,
        oldData: {
          status: sr.status,
          stockStatus: sr.stock_status,
        },
        newData: {
          returnNo: sr.return_no,
          status: sr.status,
          stockStatus: 'completed',
          receiptReference: payload.reference,
          movementCount: movementsToPost.length,
        },
        ipAddress,
      });

      const updated = await repo.findSalesReturnById(client, sr.id);
      await client.query('COMMIT');

      return formatSalesReturnRecord(updated);
    } catch (err) {
      try {
        await client.query('ROLLBACK');
      } catch (_) {
        // ignore rollback error
      }
      throw err;
    } finally {
      client.release();
    }
  };

  const settleSalesReturn = async ({ user, accountIds, ipAddress, returnId, payload }) => {
    const client = await pool.connect();
    try {
      await client.query('BEGIN');

      const sr = await repo.lockSalesReturnForApproval(client, returnId);
      if (!sr) {
        throw ApiError.notFound(`Sales return ${returnId} not found`);
      }

      if (!accountIds.includes(Number(sr.business_account_id))) {
        throw ApiError.forbidden('You do not have access to this sales return account');
      }

      if (!user.isOwner) {
        const allowedAccount = await repo.hasBusinessAccountAccess(
          client,
          user.id,
          sr.business_account_id
        );
        if (!allowedAccount) {
          throw ApiError.forbidden('You do not have access to this business account');
        }
      }

      if (payload.clientRequestId && repo.findSettlementByClientRequestId) {
        const existingStl = await repo.findSettlementByClientRequestId(
          client,
          payload.clientRequestId
        );
        if (existingStl) {
          if (!settlementMatchesPayload(existingStl, sr.id, payload)) {
            throw ApiError.conflict(
              `Idempotency conflict: clientRequestId "${payload.clientRequestId}" was already used with a different settlement payload`
            );
          }
          const existingReturn = await repo.findSalesReturnById(client, sr.id);
          await client.query('COMMIT');
          return {
            returnRecord: formatSalesReturnRecord(existingReturn),
            settlement: formatSettlementRecord(existingStl),
            idempotentReplay: true,
          };
        }
      }

      if (sr.status !== 'approved') {
        throw ApiError.conflict(
          `Sales return ${sr.return_no} cannot accept settlements while status is "${sr.status}"`
        );
      }

      await repo.lockSalesReturnItems(client, sr.id);
      const existingSettlements = await repo.lockSalesReturnSettlements(client, sr.id);

      const settledSoFarPaise = existingSettlements.reduce((sum, s) => sum + toPaise(s.amount), 0);
      const approvedTotalPaise = toPaise(sr.total_amount);
      const outstandingPaise = approvedTotalPaise - settledSoFarPaise;

      if (payload.amountPaise > outstandingPaise) {
        throw ApiError.conflict(
          `Settlement amount (${payload.amount.toFixed(2)}) exceeds outstanding balance (${fromPaise(Math.max(0, outstandingPaise)).toFixed(2)}) for ${sr.return_no}`
        );
      }

      const newSettledPaise = settledSoFarPaise + payload.amountPaise;
      const nextSettlementStatus =
        newSettledPaise === approvedTotalPaise ? 'completed' : 'partial';

      const inserted = await repo.insertReturnSettlement(client, {
        salesReturnId: sr.id,
        method: payload.method,
        amount: payload.amount,
        referenceNumber: payload.referenceNumber,
        notes: payload.notes,
        clientRequestId: payload.clientRequestId,
        recordedBy: user.id,
      });

      await repo.updateSalesReturnSettlementStatus(client, sr.id, nextSettlementStatus);

      await repo.insertReturnHistory(client, {
        salesReturnId: sr.id,
        eventType: 'settlement_recorded',
        actorId: user.id,
        actorName: user.fullName,
        note:
          payload.referenceNumber ||
          `${payload.method}: ₹${payload.amount.toFixed(2)}`,
      });

      await repo.insertAuditLog(client, {
        userId: user.id,
        branchId: Number(sr.business_account_id),
        action: 'settle',
        entityType: 'sales_return',
        entityId: sr.id,
        oldData: {
          status: sr.status,
          settlementStatus: sr.settlement_status,
          settledAmount: fromPaise(settledSoFarPaise),
        },
        newData: {
          returnNo: sr.return_no,
          settlementId: Number(inserted.id),
          method: payload.method,
          amount: payload.amount,
          settlementStatus: nextSettlementStatus,
          settledAmount: fromPaise(newSettledPaise),
        },
        ipAddress,
      });

      const updated = await repo.findSalesReturnById(client, sr.id);
      await client.query('COMMIT');

      return {
        returnRecord: formatSalesReturnRecord(updated),
        settlement: formatSettlementRecord({ ...inserted, recorded_by_name: user.fullName }),
        idempotentReplay: false,
      };
    } catch (err) {
      try {
        await client.query('ROLLBACK');
      } catch (_) {
        // ignore rollback error
      }

      if (
        err &&
        err.code === '23505' &&
        payload.clientRequestId &&
        String(err.constraint || '').includes('client_request')
      ) {
        const existingStl = await repo.findSettlementByClientRequestId(
          pool,
          payload.clientRequestId
        );
        if (existingStl) {
          if (!settlementMatchesPayload(existingStl, returnId, payload)) {
            throw ApiError.conflict(
              `Idempotency conflict: clientRequestId "${payload.clientRequestId}" was already used with a different settlement payload`
            );
          }
          const existingReturn = await repo.findSalesReturnById(pool, returnId);
          return {
            returnRecord: formatSalesReturnRecord(existingReturn),
            settlement: formatSettlementRecord(existingStl),
            idempotentReplay: true,
          };
        }
      }
      throw err;
    } finally {
      client.release();
    }
  };

  const completeSalesReturn = async ({ user, accountIds, ipAddress, returnId, payload }) => {
    const client = await pool.connect();
    try {
      await client.query('BEGIN');

      const sr = await repo.lockSalesReturnForApproval(client, returnId);
      if (!sr) {
        throw ApiError.notFound(`Sales return ${returnId} not found`);
      }

      if (!accountIds.includes(Number(sr.business_account_id))) {
        throw ApiError.forbidden('You do not have access to this sales return account');
      }

      if (!user.isOwner) {
        const allowedAccount = await repo.hasBusinessAccountAccess(
          client,
          user.id,
          sr.business_account_id
        );
        if (!allowedAccount) {
          throw ApiError.forbidden('You do not have access to this business account');
        }
      }

      if (sr.status !== 'approved') {
        throw ApiError.conflict(
          `Sales return ${sr.return_no} cannot be completed from status "${sr.status}"`
        );
      }

      if (sr.stock_status !== 'completed') {
        throw ApiError.conflict(
          `Sales return ${sr.return_no} cannot be completed until stock receipt is completed (stock_status: "${sr.stock_status}")`
        );
      }

      if (sr.settlement_status !== 'completed') {
        throw ApiError.conflict(
          `Sales return ${sr.return_no} cannot be completed until settlement is completed (settlement_status: "${sr.settlement_status}")`
        );
      }

      await repo.lockSalesReturnItems(client, sr.id);
      const settlements = await repo.lockSalesReturnSettlements(client, sr.id);

      const hasStockMovements = repo.hasSalesReturnStockMovements
        ? await repo.hasSalesReturnStockMovements(client, sr.id)
        : true;
      if (!hasStockMovements) {
        throw ApiError.conflict(
          `Sales return ${sr.return_no} has no recorded stock movements`
        );
      }

      const settledPaise = settlements.reduce((sum, s) => sum + toPaise(s.amount), 0);
      const approvedTotalPaise = toPaise(sr.total_amount);
      if (settledPaise !== approvedTotalPaise) {
        throw ApiError.conflict(
          `Sales return ${sr.return_no} settled amount (${fromPaise(settledPaise).toFixed(2)}) does not match approved total (${fromPaise(approvedTotalPaise).toFixed(2)})`
        );
      }

      await repo.updateSalesReturnCompletion(client, sr.id);

      await repo.insertReturnHistory(client, {
        salesReturnId: sr.id,
        eventType: 'completed',
        actorId: user.id,
        actorName: user.fullName,
        note: payload.notes || 'Stock movement and full settlement completed',
      });

      await repo.insertAuditLog(client, {
        userId: user.id,
        branchId: Number(sr.business_account_id),
        action: 'complete',
        entityType: 'sales_return',
        entityId: sr.id,
        oldData: {
          status: sr.status,
          stockStatus: sr.stock_status,
          settlementStatus: sr.settlement_status,
        },
        newData: {
          returnNo: sr.return_no,
          status: 'completed',
          stockStatus: 'completed',
          settlementStatus: 'completed',
          totalAmount: Number(sr.total_amount),
        },
        ipAddress,
      });

      const updated = await repo.findSalesReturnById(client, sr.id);
      await client.query('COMMIT');

      return formatSalesReturnRecord(updated);
    } catch (err) {
      try {
        await client.query('ROLLBACK');
      } catch (_) {
        // ignore rollback error
      }
      throw err;
    } finally {
      client.release();
    }
  };

  const listSalesReturns = async ({ user, accountIds, query }) => {
    const offset = (query.page - 1) * query.limit;
    const { totalCount, rows } = await repo.listSalesReturns(pool, {
      accountIds,
      userId: user.id,
      isOwner: Boolean(user.isOwner),
      search: query.search,
      status: query.status,
      stockStatus: query.stockStatus,
      settlementStatus: query.settlementStatus,
      customerId: query.customerId,
      fromDate: query.fromDate,
      toDate: query.toDate,
      limit: query.limit,
      offset,
      sortBy: query.sortBy,
      sortOrder: query.sortOrder,
    });

    const totalPages = totalCount === 0 ? 0 : Math.ceil(totalCount / query.limit);

    let itemsByReturnId = null;
    if (query.includeItems && rows.length > 0 && repo.findSalesReturnItemsByReturnIds) {
      const returnIds = rows.map((r) => Number(r.id));
      itemsByReturnId = await repo.findSalesReturnItemsByReturnIds(pool, returnIds);
    }

    return {
      items: rows.map((row) => {
        const summary = formatSalesReturnSummary(row);
        if (!itemsByReturnId) return summary;
        const rowItems = itemsByReturnId.get(Number(row.id)) || [];
        return {
          ...summary,
          items: rowItems.map(formatSalesReturnItem),
          history: [],
        };
      }),
      meta: {
        totalCount,
        page: query.page,
        pageSize: query.limit,
        totalPages,
      },
    };
  };

  const listEligibleSalesInvoices = async ({ user, accountIds, businessAccountIds = null, query }) => {
    const offset = (query.page - 1) * query.limit;
    const { totalCount, invoices, itemsByInvoiceId } = await repo.listEligibleSalesInvoices(pool, {
      accountIds,
      businessAccountIds,
      userId: user.id,
      isOwner: Boolean(user.isOwner),
      search: query.search,
      customerId: query.customerId,
      dateFrom: query.dateFrom || null,
      dateTo: query.dateTo || null,
      status: query.status || null,
      limit: query.limit,
      offset,
    });

    const items = invoices.map((inv) => {
      const rawItems = itemsByInvoiceId.get(Number(inv.id)) || [];
      const grandTotal = Number(inv.grand_total);
      const paidAmount = Number(inv.paid_amount || 0);
      const outstandingAmount = Math.max(0, Number((grandTotal - paidAmount).toFixed(2)));
      return {
        documentId: String(inv.id),
        documentNumber: inv.invoice_no,
        returnType: 'sales',
        branchId: String(inv.business_account_id),
        branchName: inv.branch_name,
        documentDate: toIsoDateTimestamp(inv.invoice_date),
        documentStatus: inv.status,
        grandTotal,
        paidAmount,
        outstandingAmount,
        party: {
          partyId: String(inv.party_id),
          name: inv.party_name,
          phone: inv.party_phone || null,
          email: inv.party_email || null,
          address: inv.party_address || null,
          gstNumber: inv.party_gstin || null,
        },
        items: rawItems.map((line) => {
          const origMillis = toMillis(line.original_quantity);
          const reservedMillis = toMillis(line.reserved_qty || 0);
          const remainingMillis = Math.max(0, origMillis - reservedMillis);
          const unitPricePaise =
            origMillis > 0
              ? Math.round((Number(line.line_total) / Number(line.original_quantity)) * 100)
              : 0;
          return {
            lineId: String(line.id),
            productId: String(line.product_id),
            productCode: line.product_code || null,
            productName: line.product_name,
            unit: line.unit || null,
            originalQuantityMillis: origMillis,
            reservedQuantityMillis: reservedMillis,
            remainingQuantityMillis: remainingMillis,
            quantityScaleFactor: QUANTITY_SCALE_FACTOR,
            unitPricePaise,
            rate: Number(line.rate),
            gstRate: Number(line.gst_rate),
            lineTotal: Number(line.line_total),
          };
        }),
      };
    });

    const dummyDocs = getDummyEligibleSalesInvoices({
      accountIds,
      search: query.search,
      customerId: query.customerId,
    });
    const existingIds = new Set(items.map((doc) => doc.documentId));
    const mergedItems = [
      ...items,
      ...dummyDocs.filter((doc) => !existingIds.has(doc.documentId)),
    ];
    const mergedTotalCount = totalCount + mergedItems.length - items.length;
    const totalPages = mergedTotalCount === 0 ? 0 : Math.ceil(mergedTotalCount / query.limit);

    return {
      items: mergedItems,
      meta: {
        totalCount: mergedTotalCount,
        page: query.page,
        pageSize: query.limit,
        totalPages,
      },
    };
  };

  const getSalesReturnById = async ({ user, accountIds, returnId }) => {
    const record = await repo.findSalesReturnDetailById(pool, {
      returnId,
      accountIds,
      userId: user.id,
      isOwner: Boolean(user.isOwner),
    });
    if (!record) {
      throw ApiError.notFound(`Sales return ${returnId} not found`);
    }
    return formatSalesReturnRecord(record);
  };

  const getSalesReturnStockAdjustments = async ({ user, accountIds, returnId }) => {
    const rows = await repo.findSalesReturnStockAdjustments(pool, {
      returnId,
      accountIds,
      userId: user.id,
      isOwner: Boolean(user.isOwner),
    });
    if (!rows) {
      throw ApiError.notFound(`Sales return ${returnId} not found`);
    }
    return rows.map((row) => ({
      adjustmentId: String(row.id),
      returnId: String(row.ref_id),
      returnItemId: String(row.sales_return_item_id || row.ref_id),
      returnType: 'sales',
      productId: String(row.product_id),
      productName: row.product_name,
      branchId: String(row.business_account_id),
      direction: 'stockIn',
      condition: row.condition === 'damaged' ? 'damaged' : 'resalable',
      quantityMillis: toMillis(row.quantity),
      quantityScaleFactor: QUANTITY_SCALE_FACTOR,
      occurredAt: toIsoTimestamp(row.received_at || row.created_at),
      createdAt: toIsoTimestamp(row.created_at),
      createdBy: row.created_by_name || null,
      reference: row.receipt_reference || row.notes || null,
    }));
  };

  return {
    listSalesReturns,
    listEligibleSalesInvoices,
    getSalesReturnById,
    getSalesReturnStockAdjustments,
    createSalesReturn,
    approveSalesReturn,
    rejectSalesReturn,
    cancelSalesReturn,
    receiveSalesReturnStock,
    settleSalesReturn,
    completeSalesReturn,
  };
};

const defaultService = createSalesReturnService();
exports.listSalesReturns = defaultService.listSalesReturns;
exports.listEligibleSalesInvoices = defaultService.listEligibleSalesInvoices;
exports.getSalesReturnById = defaultService.getSalesReturnById;
exports.getSalesReturnStockAdjustments = defaultService.getSalesReturnStockAdjustments;
exports.createSalesReturn = defaultService.createSalesReturn;
exports.approveSalesReturn = defaultService.approveSalesReturn;
exports.rejectSalesReturn = defaultService.rejectSalesReturn;
exports.cancelSalesReturn = defaultService.cancelSalesReturn;
exports.receiveSalesReturnStock = defaultService.receiveSalesReturnStock;
exports.settleSalesReturn = defaultService.settleSalesReturn;
exports.completeSalesReturn = defaultService.completeSalesReturn;
exports.createSalesReturnService = createSalesReturnService;
exports.formatSalesReturnRecord = formatSalesReturnRecord;
exports.getFiscalYear = getFiscalYear;
