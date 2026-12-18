const db = require('../../config/db');
const ApiError = require('../../utils/ApiError');
const sharedRepo = require('./returns.repository');
const purchaseRepo = require('./purchase_returns.repository');
const { QUANTITY_SCALE_FACTOR } = require('./purchase_returns.validation');
const {
  getDummyEligiblePurchaseInvoices,
} = require('./providers/dummyInvoice.provider');

const toPaise = (value) => Math.round((Number(value) + Number.EPSILON) * 100);
const fromPaise = (paise) => paise / 100;
const toMillis = (value) => Math.round(Number(value) * QUANTITY_SCALE_FACTOR);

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

const toIsoTimestamp = (value) => {
  if (!value) return null;
  if (value instanceof Date) return value.toISOString();
  const parsed = new Date(value);
  return Number.isNaN(parsed.getTime()) ? String(value) : parsed.toISOString();
};

const toIsoDateTimestamp = (value) => {
  if (!value) return null;
  if (value instanceof Date) return value.toISOString();
  const str = String(value);
  if (/^\d{4}-\d{2}-\d{2}$/.test(str)) {
    return `${str}T00:00:00.000Z`;
  }
  return toIsoTimestamp(value);
};

const calculatePurchaseLineFinancials = (orig, qty) => {
  if (qty <= 0) {
    return { lineTaxable: 0, lineGst: 0, lineTotal: 0 };
  }
  const origQty = Number(orig.quantity);
  const taxablePaise = Math.round((toPaise(orig.taxable_value) / origQty) * qty);
  const gstPaise = Math.round((toPaise(orig.gst_amount) / origQty) * qty);
  return {
    lineTaxable: fromPaise(taxablePaise),
    lineGst: fromPaise(gstPaise),
    lineTotal: fromPaise(taxablePaise + gstPaise),
  };
};

const calculateReconciledPurchaseLineFinancials = ({
  orig,
  approvedQty,
  approvedQtyMillis,
  previousApprovedRows,
}) => {
  if (approvedQtyMillis <= 0) {
    return { lineTaxable: 0, lineGst: 0, lineTotal: 0 };
  }

  const origQtyMillis = toMillis(orig.quantity);
  let prevApprovedMillis = 0;
  let prevTaxablePaise = 0;
  let prevGstPaise = 0;

  for (const prev of previousApprovedRows || []) {
    prevApprovedMillis += toMillis(prev.approvedQuantity);
    const prevCalc = calculatePurchaseLineFinancials(orig, prev.approvedQuantity);
    prevTaxablePaise += toPaise(prevCalc.lineTaxable);
    prevGstPaise += toPaise(prevCalc.lineGst);
  }

  if (prevApprovedMillis + approvedQtyMillis === origQtyMillis) {
    const taxablePaise = Math.max(0, toPaise(orig.taxable_value) - prevTaxablePaise);
    const gstPaise = Math.max(0, toPaise(orig.gst_amount) - prevGstPaise);
    return {
      lineTaxable: fromPaise(taxablePaise),
      lineGst: fromPaise(gstPaise),
      lineTotal: fromPaise(taxablePaise + gstPaise),
    };
  }

  return calculatePurchaseLineFinancials(orig, approvedQty);
};

const payloadsMatch = (existingRecord, payload) => {
  const { header, items } = existingRecord;
  if (Number(header.purchase_id) !== payload.purchaseId) return false;
  if (String(header.return_date).slice(0, 10) !== payload.returnDate) return false;
  if ((header.reason || '') !== payload.reason) return false;
  if ((header.notes || null) !== payload.notes) return false;
  if ((header.preferred_settlement_method || null) !== payload.preferredSettlementMethod) {
    return false;
  }

  if (items.length !== payload.items.length) return false;
  const existingMap = new Map(
    items.map((i) => [Number(i.purchase_item_id), toMillis(i.requested_quantity)])
  );
  for (const item of payload.items) {
    if (existingMap.get(item.purchaseItemId) !== item.requestedQuantityMillis) {
      return false;
    }
  }
  return true;
};

const formatPurchaseSettlementRecord = (row) => ({
  settlementId: String(row.id),
  returnId: String(row.purchase_return_id),
  returnType: 'purchase',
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

const settlementMatchesPayload = (existing, purchaseReturnId, payload) =>
  existing.return_type === 'purchase' &&
  Number(existing.purchase_return_id) === Number(purchaseReturnId) &&
  existing.method === payload.method &&
  toPaise(existing.amount) === payload.amountPaise &&
  (existing.reference_number || null) === payload.referenceNumber &&
  (existing.notes || null) === payload.notes;

const formatPurchaseReturnItem = (item) => {
  const purchQty = Number(item.purchase_item_quantity || 0);
  const purchLineTotal = Number(item.purchase_item_line_total || 0);
  const unitPricePaise =
    purchQty > 0
      ? Math.round((purchLineTotal / purchQty) * 100)
      : Math.round((Number(item.line_total) / Number(item.requested_quantity)) * 100);

  return {
    returnItemId: String(item.id),
    sourceLineId: String(item.purchase_item_id),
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

const formatPurchaseReturnRecord = ({ header, items, history, settlements = [] }) => {
  const settledPaise = settlements.reduce((sum, s) => sum + toPaise(s.amount), 0);
  const totalPaise = toPaise(header.total_amount);
  const outstandingPaise = Math.max(0, totalPaise - settledPaise);

  return {
    returnId: String(header.id),
    returnNumber: header.return_no,
    returnType: 'purchase',
    sourceDocumentId: String(header.purchase_id),
    sourceDocumentNumber: header.purchase_no,
    branchId: String(header.business_account_id),
    branchName: header.branch_name,
    partyId: String(header.supplier_id),
    partyName: header.supplier_name,
    partyPhone: header.supplier_phone || null,
    returnDate: toIsoDateTimestamp(header.return_date),
    reason: header.reason || '',
    notes: header.notes || null,
    preferredSettlementMethod: header.preferred_settlement_method
      ? DB_TO_FLUTTER_SETTLEMENT_METHOD[header.preferred_settlement_method] ||
        header.preferred_settlement_method
      : null,
    status: header.status,
    approvalStatus: header.approval_status,
    stockMovementStatus: DB_TO_FLUTTER_STOCK_STATUS[header.stock_status] || header.stock_status,
    settlementStatus: header.settlement_status,
    items: items.map(formatPurchaseReturnItem),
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
    dispatchCarrier: header.dispatch_carrier || null,
    dispatchReference: header.dispatch_reference || null,
    dispatchedBy: header.dispatched_by_name || null,
    dispatchedAt: toIsoTimestamp(header.dispatched_at),
    clientRequestId: header.client_request_id || null,
    taxableValue: Number(header.taxable_value),
    gstAmount: Number(header.gst_amount),
    totalAmount: Number(header.total_amount),
    settledAmount: fromPaise(settledPaise),
    outstandingAmount: fromPaise(outstandingPaise),
    outstandingAmountPaise: outstandingPaise,
    settlements: settlements.map(formatPurchaseSettlementRecord),
  };
};

const formatPurchaseReturnSummary = (row) => ({
  returnId: String(row.id),
  returnNumber: row.return_no,
  returnType: 'purchase',
  sourceDocumentId: String(row.purchase_id),
  sourceDocumentNumber: row.purchase_no,
  branchId: String(row.business_account_id),
  branchName: row.branch_name,
  partyId: String(row.supplier_id),
  partyName: row.supplier_name,
  partyPhone: row.supplier_phone || null,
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
  dispatchedAt: toIsoTimestamp(row.dispatched_at),
  completedAt: toIsoTimestamp(row.completed_at),
  createdBy: row.created_by_name || null,
});

const createPurchaseReturnService = ({
  pool = db.pool,
  repo = { ...sharedRepo, ...purchaseRepo },
} = {}) => {
  const verifyReturnAccess = async (client, pr, user, accountIds) => {
    if (!accountIds.includes(Number(pr.business_account_id))) {
      throw ApiError.forbidden('You do not have access to this purchase return account');
    }
    if (!user.isOwner) {
      const allowedAccount = await repo.hasBusinessAccountAccess(
        client,
        user.id,
        pr.business_account_id
      );
      if (!allowedAccount) {
        throw ApiError.forbidden('You do not have access to this business account');
      }
    }
  };

  const createPurchaseReturn = async ({ user, accountIds, ipAddress, payload }) => {
    const client = await pool.connect();
    try {
      await client.query('BEGIN');

      if (payload.clientRequestId) {
        const existing = await repo.findPurchaseReturnByClientRequestId(
          client,
          payload.clientRequestId
        );
        if (existing) {
          if (!payloadsMatch(existing, payload)) {
            throw ApiError.conflict(
              'clientRequestId has already been used with a different purchase return payload'
            );
          }
          await verifyReturnAccess(client, existing.header, user, accountIds);
          await client.query('COMMIT');
          return {
            returnRecord: formatPurchaseReturnRecord(existing),
            idempotentReplay: true,
          };
        }
      }

      const purchase = await repo.findPurchaseByIdForUpdate(client, payload.purchaseId);
      if (!purchase) {
        throw ApiError.notFound(`Purchase ${payload.purchaseId} not found`);
      }

      if (!accountIds.includes(Number(purchase.business_account_id))) {
        throw ApiError.forbidden('You do not have access to this purchase account');
      }

      if (!user.isOwner) {
        const allowedAccount = await repo.hasBusinessAccountAccess(
          client,
          user.id,
          purchase.business_account_id
        );
        if (!allowedAccount) {
          throw ApiError.forbidden('You do not have access to this business account');
        }
      }

      if (purchase.status !== 'received') {
        throw ApiError.badRequest(
          `Only received purchases can be returned (current status: "${purchase.status}")`
        );
      }

      if (payload.supplierId !== null && payload.supplierId !== undefined && Number(purchase.supplier_id) !== payload.supplierId) {
        throw ApiError.badRequest(
          `Purchase ${purchase.purchase_no} does not belong to supplier ${payload.supplierId}`
        );
      }

      const purchaseItems = await repo.findPurchaseItemsByPurchaseId(client, purchase.id);
      const purchaseItemMap = new Map(purchaseItems.map((row) => [Number(row.id), row]));
      const reservedMap = await repo.getReservedPurchaseQuantitiesByItem(client, purchase.id);

      let totalTaxablePaise = 0;
      let totalGstPaise = 0;
      const itemsToInsert = [];

      for (const reqItem of payload.items) {
        const orig = purchaseItemMap.get(reqItem.purchaseItemId);
        if (!orig) {
          throw ApiError.badRequest(
            `Purchase item ${reqItem.purchaseItemId} does not belong to purchase ${purchase.purchase_no}`
          );
        }

        const origMillis = toMillis(orig.quantity);
        const reservedMillis = toMillis(reservedMap.get(reqItem.purchaseItemId) || 0);
        const remainingMillis = origMillis - reservedMillis;

        if (reqItem.requestedQuantityMillis > remainingMillis) {
          throw ApiError.conflict(
            `Requested quantity for "${orig.product_name}" (${reqItem.requestedQuantityMillis / QUANTITY_SCALE_FACTOR}) exceeds remaining returnable quantity (${Math.max(0, remainingMillis) / QUANTITY_SCALE_FACTOR})`
          );
        }

        const { lineTaxable, lineGst, lineTotal } = calculatePurchaseLineFinancials(
          orig,
          reqItem.requestedQuantity
        );

        totalTaxablePaise += toPaise(lineTaxable);
        totalGstPaise += toPaise(lineGst);

        itemsToInsert.push({
          purchaseItemId: reqItem.purchaseItemId,
          productId: Number(orig.product_id),
          requestedQuantity: reqItem.requestedQuantity,
          rate: Number(orig.rate),
          gstRate: Number(orig.gst_rate),
          lineTotal,
        });
      }

      const totalAmountPaise = totalTaxablePaise + totalGstPaise;
      const fiscalYear = getFiscalYear(payload.returnDate);
      const seq = await repo.nextDocumentNumber(
        client,
        purchase.business_account_id,
        'purchase_return',
        fiscalYear
      );

      const purchaseReturnId = await repo.insertPurchaseReturn(client, {
        businessAccountId: purchase.business_account_id,
        branchId: purchase.business_account_id,
        sequenceId: seq.out_sequence_id,
        seqNo: seq.out_seq_no,
        returnNo: seq.out_doc_no,
        fiscalYear,
        purchaseId: purchase.id,
        supplierId: purchase.supplier_id,
        returnDate: payload.returnDate,
        reason: payload.reason,
        notes: payload.notes,
        preferredSettlementMethod: payload.preferredSettlementMethod,
        taxableValue: fromPaise(totalTaxablePaise),
        gstAmount: fromPaise(totalGstPaise),
        totalAmount: fromPaise(totalAmountPaise),
        clientRequestId: payload.clientRequestId,
        createdBy: user.id,
      });

      await repo.insertPurchaseReturnItems(client, purchaseReturnId, itemsToInsert);

      await repo.insertPurchaseReturnHistory(client, {
        purchaseReturnId,
        eventType: 'created',
        actorId: user.id,
        actorName: user.fullName,
        note: payload.reason,
      });

      await repo.insertAuditLog(client, {
        userId: user.id,
        branchId: purchase.business_account_id,
        action: 'create',
        entityType: 'purchase_return',
        entityId: purchaseReturnId,
        oldData: null,
        newData: {
          returnNo: seq.out_doc_no,
          purchaseId: purchase.id,
          purchaseNo: purchase.purchase_no,
          totalAmount: fromPaise(totalAmountPaise),
          itemCount: itemsToInsert.length,
        },
        ipAddress,
      });

      const created = await repo.findPurchaseReturnById(client, purchaseReturnId);
      await client.query('COMMIT');

      return {
        returnRecord: formatPurchaseReturnRecord(created),
        idempotentReplay: false,
      };
    } catch (err) {
      try {
        await client.query('ROLLBACK');
      } catch (_) {
        // ignore rollback error
      }
      if (err && err.code === '23505' && payload.clientRequestId) {
        const replayClient = await pool.connect();
        try {
          const existing = await repo.findPurchaseReturnByClientRequestId(
            replayClient,
            payload.clientRequestId
          );
          if (existing && payloadsMatch(existing, payload)) {
            await verifyReturnAccess(replayClient, existing.header, user, accountIds);
            return {
              returnRecord: formatPurchaseReturnRecord(existing),
              idempotentReplay: true,
            };
          }
          throw ApiError.conflict(
            'clientRequestId has already been used with a different purchase return payload'
          );
        } finally {
          replayClient.release();
        }
      }
      throw err;
    } finally {
      client.release();
    }
  };

  const approvePurchaseReturn = async ({ user, accountIds, ipAddress, returnId, payload }) => {
    const client = await pool.connect();
    try {
      await client.query('BEGIN');

      const pr = await repo.lockPurchaseReturnForUpdate(client, returnId);
      if (!pr) {
        throw ApiError.notFound(`Purchase return ${returnId} not found`);
      }
      await verifyReturnAccess(client, pr, user, accountIds);

      if (pr.status !== 'pending') {
        throw ApiError.conflict(
          `Purchase return ${pr.return_no} cannot be approved from status "${pr.status}"`
        );
      }

      const purchase = await repo.findPurchaseByIdForUpdate(client, pr.purchase_id);
      if (!purchase) {
        throw ApiError.notFound(`Original purchase ${pr.purchase_id} not found`);
      }

      const purchaseItems = await repo.findPurchaseItemsByPurchaseId(client, purchase.id);
      const purchaseItemMap = new Map(purchaseItems.map((row) => [Number(row.id), row]));
      const existingReturnItems = await repo.lockPurchaseReturnItems(client, pr.id);
      const existingItemMap = new Map(existingReturnItems.map((row) => [Number(row.id), row]));

      if (payload.items.length !== existingReturnItems.length) {
        throw ApiError.badRequest(
          `Approval payload must include all ${existingReturnItems.length} return item(s)`
        );
      }

      const payloadItemIds = new Set(payload.items.map((i) => i.returnItemId));
      for (const existingItem of existingReturnItems) {
        if (!payloadItemIds.has(Number(existingItem.id))) {
          throw ApiError.badRequest(
            `Missing returnItemId ${existingItem.id} in approval items`
          );
        }
      }

      const prevApprovedMap = await repo.getPreviouslyApprovedPurchaseItemsByPurchaseId(
        client,
        purchase.id,
        pr.id
      );

      let totalApprovedMillis = 0;
      let totalTaxablePaise = 0;
      let totalGstPaise = 0;
      const itemUpdates = [];

      for (const entry of payload.items) {
        const existingItem = existingItemMap.get(entry.returnItemId);
        if (!existingItem) {
          throw ApiError.badRequest(
            `Return item ${entry.returnItemId} does not belong to purchase return ${pr.return_no}`
          );
        }

        const requestedMillis = toMillis(existingItem.requested_quantity);
        if (entry.approvedQuantityMillis > requestedMillis) {
          throw ApiError.badRequest(
            `Approved quantity for "${existingItem.product_name}" (${entry.approvedQuantity}) cannot exceed requested quantity (${Number(existingItem.requested_quantity)})`
          );
        }

        if (entry.approvedQuantityMillis > 0 && !entry.isConditionInspected) {
          throw ApiError.badRequest(
            `Return item "${existingItem.product_name}" must complete condition inspection when approved quantity is greater than zero`
          );
        }

        if (entry.isConditionInspected) {
          if (
            entry.resalableQuantityMillis + entry.damagedQuantityMillis !==
            entry.approvedQuantityMillis
          ) {
            throw ApiError.badRequest(
              `Resalable + damaged quantities must equal approved quantity for "${existingItem.product_name}"`
            );
          }
        } else if (entry.resalableQuantityMillis !== 0 || entry.damagedQuantityMillis !== 0) {
          throw ApiError.badRequest(
            `Resalable and damaged quantities must be zero when isConditionInspected is false for "${existingItem.product_name}"`
          );
        }

        totalApprovedMillis += entry.approvedQuantityMillis;

        const orig = purchaseItemMap.get(Number(existingItem.purchase_item_id));
        if (!orig) {
          throw ApiError.notFound(
            `Original purchase item ${existingItem.purchase_item_id} not found`
          );
        }

        const { lineTaxable, lineGst, lineTotal } = calculateReconciledPurchaseLineFinancials({
          orig,
          approvedQty: entry.approvedQuantity,
          approvedQtyMillis: entry.approvedQuantityMillis,
          previousApprovedRows: prevApprovedMap.get(Number(existingItem.purchase_item_id)) || [],
        });

        totalTaxablePaise += toPaise(lineTaxable);
        totalGstPaise += toPaise(lineGst);

        itemUpdates.push({
          returnItemId: entry.returnItemId,
          approvedQuantity: entry.approvedQuantity,
          resalableQuantity: entry.resalableQuantity,
          damagedQuantity: entry.damagedQuantity,
          isConditionInspected: entry.isConditionInspected,
          inspectionNotes: entry.inspectionNotes,
          lineTotal,
        });
      }

      if (totalApprovedMillis <= 0) {
        throw ApiError.badRequest(
          'At least one item must have a positive approved quantity; use reject if denying the entire return'
        );
      }

      for (const itemUpdate of itemUpdates) {
        await repo.updatePurchaseReturnItemApproval(client, itemUpdate);
      }

      const totalAmountPaise = totalTaxablePaise + totalGstPaise;

      await repo.updatePurchaseReturnApproval(client, {
        purchaseReturnId: pr.id,
        approvedBy: user.id,
        notes: payload.notes,
        taxableValue: fromPaise(totalTaxablePaise),
        gstAmount: fromPaise(totalGstPaise),
        totalAmount: fromPaise(totalAmountPaise),
      });

      await repo.insertPurchaseReturnHistory(client, {
        purchaseReturnId: pr.id,
        eventType: 'approved',
        actorId: user.id,
        actorName: user.fullName,
        note: payload.notes || 'Approved after condition inspection',
      });

      await repo.insertAuditLog(client, {
        userId: user.id,
        branchId: Number(pr.business_account_id),
        action: 'approve',
        entityType: 'purchase_return',
        entityId: pr.id,
        oldData: { status: pr.status, totalAmount: Number(pr.total_amount) },
        newData: {
          returnNo: pr.return_no,
          status: 'approved',
          totalAmount: fromPaise(totalAmountPaise),
        },
        ipAddress,
      });

      const updated = await repo.findPurchaseReturnById(client, pr.id);
      await client.query('COMMIT');

      return formatPurchaseReturnRecord(updated);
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

  const rejectPurchaseReturn = async ({ user, accountIds, ipAddress, returnId, payload }) => {
    const client = await pool.connect();
    try {
      await client.query('BEGIN');

      const pr = await repo.lockPurchaseReturnForUpdate(client, returnId);
      if (!pr) {
        throw ApiError.notFound(`Purchase return ${returnId} not found`);
      }
      await verifyReturnAccess(client, pr, user, accountIds);

      if (pr.status !== 'pending') {
        throw ApiError.conflict(
          `Purchase return ${pr.return_no} cannot be rejected from status "${pr.status}"`
        );
      }

      await repo.updatePurchaseReturnRejection(client, {
        purchaseReturnId: pr.id,
        rejectedBy: user.id,
        rejectionReason: payload.rejectionReason,
      });

      await repo.insertPurchaseReturnHistory(client, {
        purchaseReturnId: pr.id,
        eventType: 'rejected',
        actorId: user.id,
        actorName: user.fullName,
        note: payload.rejectionReason,
      });

      await repo.insertAuditLog(client, {
        userId: user.id,
        branchId: Number(pr.business_account_id),
        action: 'reject',
        entityType: 'purchase_return',
        entityId: pr.id,
        oldData: { status: pr.status },
        newData: {
          returnNo: pr.return_no,
          status: 'rejected',
          rejectionReason: payload.rejectionReason,
        },
        ipAddress,
      });

      const updated = await repo.findPurchaseReturnById(client, pr.id);
      await client.query('COMMIT');

      return formatPurchaseReturnRecord(updated);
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

  const cancelPurchaseReturn = async ({ user, accountIds, ipAddress, returnId, payload }) => {
    const client = await pool.connect();
    try {
      await client.query('BEGIN');

      const pr = await repo.lockPurchaseReturnForUpdate(client, returnId);
      if (!pr) {
        throw ApiError.notFound(`Purchase return ${returnId} not found`);
      }
      await verifyReturnAccess(client, pr, user, accountIds);

      if (pr.status !== 'pending' && pr.status !== 'approved') {
        throw ApiError.conflict(
          `Purchase return ${pr.return_no} cannot be cancelled from status "${pr.status}"`
        );
      }

      if (pr.status === 'approved') {
        const hasMovements = await repo.hasPurchaseReturnStockMovements(client, pr.id);
        if (pr.stock_status === 'completed' || hasMovements) {
          throw ApiError.conflict(
            `Purchase return ${pr.return_no} cannot be cancelled after stock has been dispatched`
          );
        }

        const hasSettlements = await repo.hasPurchaseReturnSettlements(client, pr.id);
        if (pr.settlement_status !== 'pending' || hasSettlements) {
          throw ApiError.conflict(
            `Purchase return ${pr.return_no} cannot be cancelled after settlement has been recorded`
          );
        }
      }

      await repo.updatePurchaseReturnCancellation(client, {
        purchaseReturnId: pr.id,
        cancelledBy: user.id,
        cancellationReason: payload.cancellationReason,
      });

      await repo.insertPurchaseReturnHistory(client, {
        purchaseReturnId: pr.id,
        eventType: 'cancelled',
        actorId: user.id,
        actorName: user.fullName,
        note: payload.cancellationReason,
      });

      await repo.insertAuditLog(client, {
        userId: user.id,
        branchId: Number(pr.business_account_id),
        action: 'cancel',
        entityType: 'purchase_return',
        entityId: pr.id,
        oldData: {
          status: pr.status,
          stockStatus: pr.stock_status,
          settlementStatus: pr.settlement_status,
        },
        newData: {
          returnNo: pr.return_no,
          status: 'cancelled',
          cancellationReason: payload.cancellationReason,
        },
        ipAddress,
      });

      const updated = await repo.findPurchaseReturnById(client, pr.id);
      await client.query('COMMIT');

      return formatPurchaseReturnRecord(updated);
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

  const preparePurchaseReturnDispatch = async ({
    user,
    accountIds,
    ipAddress,
    returnId,
    payload,
  }) => {
    const client = await pool.connect();
    try {
      await client.query('BEGIN');

      const pr = await repo.lockPurchaseReturnForUpdate(client, returnId);
      if (!pr) {
        throw ApiError.notFound(`Purchase return ${returnId} not found`);
      }
      await verifyReturnAccess(client, pr, user, accountIds);

      if (pr.status !== 'approved') {
        throw ApiError.conflict(
          `Purchase return ${pr.return_no} must be approved before preparing dispatch (current status: "${pr.status}")`
        );
      }

      if (pr.stock_status !== 'pending') {
        throw ApiError.conflict(
          `Purchase return ${pr.return_no} dispatch cannot be prepared from stock status "${pr.stock_status}"`
        );
      }

      await repo.updatePurchaseReturnPrepareDispatch(client, {
        purchaseReturnId: pr.id,
        preparedBy: user.id,
        dispatchCarrier: payload.dispatchCarrier,
        dispatchReference: payload.dispatchReference,
        notes: payload.notes,
      });

      const noteParts = [];
      if (payload.dispatchCarrier) noteParts.push(`Carrier: ${payload.dispatchCarrier}`);
      if (payload.dispatchReference) noteParts.push(`Ref: ${payload.dispatchReference}`);
      if (payload.notes) noteParts.push(payload.notes);

      await repo.insertPurchaseReturnHistory(client, {
        purchaseReturnId: pr.id,
        eventType: 'prepared_for_dispatch',
        actorId: user.id,
        actorName: user.fullName,
        note: noteParts.length > 0 ? noteParts.join(' • ') : 'Prepared for supplier dispatch',
      });

      await repo.insertAuditLog(client, {
        userId: user.id,
        branchId: Number(pr.business_account_id),
        action: 'prepare_dispatch',
        entityType: 'purchase_return',
        entityId: pr.id,
        oldData: { stockStatus: pr.stock_status },
        newData: {
          returnNo: pr.return_no,
          stockStatus: 'ready',
          dispatchCarrier: payload.dispatchCarrier,
          dispatchReference: payload.dispatchReference,
        },
        ipAddress,
      });

      const updated = await repo.findPurchaseReturnById(client, pr.id);
      await client.query('COMMIT');

      return formatPurchaseReturnRecord(updated);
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

  const dispatchPurchaseReturn = async ({ user, accountIds, ipAddress, returnId, payload }) => {
    const client = await pool.connect();
    try {
      await client.query('BEGIN');

      const pr = await repo.lockPurchaseReturnForUpdate(client, returnId);
      if (!pr) {
        throw ApiError.notFound(`Purchase return ${returnId} not found`);
      }
      await verifyReturnAccess(client, pr, user, accountIds);

      if (pr.status !== 'approved') {
        throw ApiError.conflict(
          `Purchase return ${pr.return_no} must be approved before dispatching stock (current status: "${pr.status}")`
        );
      }

      const existingMovements = await repo.hasPurchaseReturnStockMovements(client, pr.id);
      if ((pr.stock_status !== 'pending' && pr.stock_status !== 'ready') || existingMovements) {
        throw ApiError.conflict(
          `Physical stock dispatch for purchase return ${pr.return_no} has already been recorded`
        );
      }

      const items = await repo.lockPurchaseReturnItems(client, pr.id);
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

        const refLabel = payload.dispatchReference || pr.dispatch_reference || pr.return_no;
        const trackAccountStock =
          typeof repo.hasAccountStockRecord === 'function' &&
          (await repo.hasAccountStockRecord(
            client,
            Number(pr.business_account_id),
            Number(item.product_id)
          ));

        if (resalableMillis > 0) {
          movementsToPost.push({
            branchId: Number(pr.business_account_id),
            ...(trackAccountStock
              ? { businessAccountId: Number(pr.business_account_id) }
              : {}),
            productId: Number(item.product_id),
            movementType: 'purchase_return_out',
            quantity: -(resalableMillis / QUANTITY_SCALE_FACTOR),
            condition: 'resalable',
            refType: 'purchase_return',
            refId: pr.id,
            purchaseReturnItemId: Number(item.id),
            notes: `Purchase return ${pr.return_no} dispatch (${refLabel}) (resalable)`,
            createdBy: user.id,
          });
        }

        if (damagedMillis > 0) {
          movementsToPost.push({
            branchId: Number(pr.business_account_id),
            ...(trackAccountStock
              ? { businessAccountId: Number(pr.business_account_id) }
              : {}),
            productId: Number(item.product_id),
            movementType: 'purchase_return_out',
            quantity: -(damagedMillis / QUANTITY_SCALE_FACTOR),
            condition: 'damaged',
            refType: 'purchase_return',
            refId: pr.id,
            purchaseReturnItemId: Number(item.id),
            notes: `Purchase return ${pr.return_no} dispatch (${refLabel}) (damaged)`,
            createdBy: user.id,
          });
        }
      }

      if (movementsToPost.length === 0) {
        throw ApiError.conflict(
          `No positive approved quantities found to dispatch for ${pr.return_no}`
        );
      }

      for (const movement of movementsToPost) {
        await repo.insertPurchaseStockMovement(client, movement);
      }

      if (typeof repo.incrementPurchaseItemReturnedQuantity === 'function') {
        for (const item of items) {
          const dispatchedQty = toMillis(item.approved_quantity) / QUANTITY_SCALE_FACTOR;
          if (item.purchase_item_id && dispatchedQty > 0) {
            await repo.incrementPurchaseItemReturnedQuantity(
              client,
              Number(item.purchase_item_id),
              dispatchedQty
            );
          }
        }
      }

      await repo.updatePurchaseReturnDispatched(client, {
        purchaseReturnId: pr.id,
        dispatchedBy: user.id,
        dispatchCarrier: payload.dispatchCarrier,
        dispatchReference: payload.dispatchReference,
      });

      const effectiveCarrier = payload.dispatchCarrier || pr.dispatch_carrier;
      const effectiveRef = payload.dispatchReference || pr.dispatch_reference;
      const dispatchNote = [
        effectiveCarrier ? `Carrier: ${effectiveCarrier}` : null,
        effectiveRef ? `Ref: ${effectiveRef}` : null,
      ]
        .filter(Boolean)
        .join(' • ');

      await repo.insertPurchaseReturnHistory(client, {
        purchaseReturnId: pr.id,
        eventType: 'stock_updated',
        actorId: user.id,
        actorName: user.fullName,
        note: dispatchNote || 'Physical return dispatched to supplier',
      });

      await repo.insertAuditLog(client, {
        userId: user.id,
        branchId: Number(pr.business_account_id),
        action: 'dispatch_stock',
        entityType: 'purchase_return',
        entityId: pr.id,
        oldData: {
          status: pr.status,
          stockStatus: pr.stock_status,
        },
        newData: {
          returnNo: pr.return_no,
          status: pr.status,
          stockStatus: 'completed',
          dispatchCarrier: effectiveCarrier,
          dispatchReference: effectiveRef,
          movementCount: movementsToPost.length,
        },
        ipAddress,
      });

      const updated = await repo.findPurchaseReturnById(client, pr.id);
      await client.query('COMMIT');

      return formatPurchaseReturnRecord(updated);
    } catch (err) {
      try {
        await client.query('ROLLBACK');
      } catch (_) {
        // ignore rollback error
      }
      if (
        err &&
        (err.code === 'P0001' ||
          (err.code === '23514' && ['account_stock_quantity_check','account_stock_damaged_quantity_check'].includes(err.constraint)) ||
          /insufficient stock/i.test(err.message || ''))
      ) {
        throw ApiError.conflict(
          /insufficient stock/i.test(err.message || '')
            ? err.message
            : `Insufficient account stock to dispatch purchase return`
        );
      }
      throw err;
    } finally {
      client.release();
    }
  };

  const settlePurchaseReturn = async ({ user, accountIds, ipAddress, returnId, payload }) => {
    const client = await pool.connect();
    try {
      await client.query('BEGIN');

      const pr = await repo.lockPurchaseReturnForUpdate(client, returnId);
      if (!pr) {
        throw ApiError.notFound(`Purchase return ${returnId} not found`);
      }
      await verifyReturnAccess(client, pr, user, accountIds);

      if (payload.clientRequestId) {
        const existingSettlement = await repo.findPurchaseSettlementByClientRequestId(
          client,
          pr.id,
          payload.clientRequestId
        );
        if (existingSettlement) {
          if (!settlementMatchesPayload(existingSettlement, pr.id, payload)) {
            throw ApiError.conflict(
              'clientRequestId has already been used with a different settlement payload'
            );
          }
          const existingReturn = await repo.findPurchaseReturnById(client, pr.id);
          await client.query('COMMIT');
          return {
            returnRecord: formatPurchaseReturnRecord(existingReturn),
            settlement: formatPurchaseSettlementRecord(existingSettlement),
            idempotentReplay: true,
          };
        }
      }

      if (pr.status !== 'approved') {
        throw ApiError.conflict(
          `Purchase return ${pr.return_no} must be approved before recording settlement (current status: "${pr.status}")`
        );
      }

      if (pr.settlement_status === 'completed') {
        throw ApiError.conflict(
          `Purchase return ${pr.return_no} is already fully settled`
        );
      }

      const approvedTotalPaise = toPaise(pr.total_amount);
      if (approvedTotalPaise <= 0) {
        throw ApiError.conflict(
          `Purchase return ${pr.return_no} has no positive approved settlement amount`
        );
      }

      const priorSettlements = await repo.findPurchaseReturnSettlements(client, pr.id);
      const settledSoFarPaise = priorSettlements.reduce((sum, s) => sum + toPaise(s.amount), 0);
      const outstandingPaise = approvedTotalPaise - settledSoFarPaise;

      if (payload.amountPaise > outstandingPaise) {
        throw ApiError.conflict(
          `Settlement amount (${fromPaise(payload.amountPaise)}) exceeds outstanding amount (${fromPaise(Math.max(0, outstandingPaise))})`
        );
      }

      const newSettledPaise = settledSoFarPaise + payload.amountPaise;
      const nextSettlementStatus = newSettledPaise === approvedTotalPaise ? 'completed' : 'partial';

      const settlementId = await repo.insertPurchaseReturnSettlement(client, {
        purchaseReturnId: pr.id,
        method: payload.method,
        amount: fromPaise(payload.amountPaise),
        referenceNumber: payload.referenceNumber,
        notes: payload.notes,
        clientRequestId: payload.clientRequestId,
        recordedBy: user.id,
      });

      await repo.updatePurchaseReturnSettlementStatus(client, pr.id, nextSettlementStatus);

      await repo.insertPurchaseReturnHistory(client, {
        purchaseReturnId: pr.id,
        eventType: 'settlement_recorded',
        actorId: user.id,
        actorName: user.fullName,
        note: `${payload.method}: ${fromPaise(payload.amountPaise).toFixed(2)}${payload.referenceNumber ? ` (Ref: ${payload.referenceNumber})` : ''}`,
      });

      await repo.insertAuditLog(client, {
        userId: user.id,
        branchId: Number(pr.business_account_id),
        action: 'settle',
        entityType: 'purchase_return',
        entityId: pr.id,
        oldData: {
          settlementStatus: pr.settlement_status,
          settledAmount: fromPaise(settledSoFarPaise),
        },
        newData: {
          returnNo: pr.return_no,
          settlementId,
          method: payload.method,
          amount: fromPaise(payload.amountPaise),
          settlementStatus: nextSettlementStatus,
          settledAmount: fromPaise(newSettledPaise),
        },
        ipAddress,
      });

      const updated = await repo.findPurchaseReturnById(client, pr.id);
      const createdSettlement = updated.settlements.find((s) => Number(s.id) === settlementId);
      await client.query('COMMIT');

      return {
        returnRecord: formatPurchaseReturnRecord(updated),
        settlement: formatPurchaseSettlementRecord(createdSettlement),
        idempotentReplay: false,
      };
    } catch (err) {
      try {
        await client.query('ROLLBACK');
      } catch (_) {
        // ignore rollback error
      }
      if (err && err.code === '23505' && payload.clientRequestId) {
        const replayClient = await pool.connect();
        try {
          const existingSettlement = await repo.findPurchaseSettlementByClientRequestId(
            replayClient,
            returnId,
            payload.clientRequestId
          );
          if (existingSettlement && settlementMatchesPayload(existingSettlement, returnId, payload)) {
            const existingReturn = await repo.findPurchaseReturnById(replayClient, returnId);
            await verifyReturnAccess(replayClient, existingReturn.header, user, accountIds);
            return {
              returnRecord: formatPurchaseReturnRecord(existingReturn),
              settlement: formatPurchaseSettlementRecord(existingSettlement),
              idempotentReplay: true,
            };
          }
          throw ApiError.conflict(
            'clientRequestId has already been used with a different settlement payload'
          );
        } finally {
          replayClient.release();
        }
      }
      throw err;
    } finally {
      client.release();
    }
  };

  const completePurchaseReturn = async ({ user, accountIds, ipAddress, returnId, payload }) => {
    const client = await pool.connect();
    try {
      await client.query('BEGIN');

      const pr = await repo.lockPurchaseReturnForUpdate(client, returnId);
      if (!pr) {
        throw ApiError.notFound(`Purchase return ${returnId} not found`);
      }
      await verifyReturnAccess(client, pr, user, accountIds);

      if (pr.status !== 'approved') {
        throw ApiError.conflict(
          `Purchase return ${pr.return_no} cannot be completed from status "${pr.status}"`
        );
      }

      if (pr.stock_status !== 'completed') {
        throw ApiError.conflict(
          `Purchase return ${pr.return_no} cannot be completed before physical stock dispatch is completed (stock_status: "${pr.stock_status}")`
        );
      }

      if (pr.settlement_status !== 'completed') {
        throw ApiError.conflict(
          `Purchase return ${pr.return_no} cannot be completed before supplier settlement is completed (settlement_status: "${pr.settlement_status}")`
        );
      }

      const settlements = await repo.findPurchaseReturnSettlements(client, pr.id);
      const settledPaise = settlements.reduce((sum, s) => sum + toPaise(s.amount), 0);
      const totalPaise = toPaise(pr.total_amount);

      if (settledPaise !== totalPaise) {
        throw ApiError.conflict(
          `Purchase return ${pr.return_no} settled amount (${fromPaise(settledPaise)}) does not match approved total (${fromPaise(totalPaise)})`
        );
      }

      await repo.updatePurchaseReturnCompletion(client, pr.id);

      await repo.insertPurchaseReturnHistory(client, {
        purchaseReturnId: pr.id,
        eventType: 'completed',
        actorId: user.id,
        actorName: user.fullName,
        note: payload.notes || 'Stock dispatch and supplier settlement completed',
      });

      await repo.insertAuditLog(client, {
        userId: user.id,
        branchId: Number(pr.business_account_id),
        action: 'complete',
        entityType: 'purchase_return',
        entityId: pr.id,
        oldData: { status: pr.status },
        newData: {
          returnNo: pr.return_no,
          status: 'completed',
          totalAmount: fromPaise(totalPaise),
          settledAmount: fromPaise(settledPaise),
        },
        ipAddress,
      });

      const updated = await repo.findPurchaseReturnById(client, pr.id);
      await client.query('COMMIT');

      return formatPurchaseReturnRecord(updated);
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

  const listPurchaseReturns = async ({ user, accountIds, query }) => {
    const offset = (query.page - 1) * query.limit;
    const { totalCount, rows } = await repo.listPurchaseReturns(pool, {
      accountIds,
      userId: user.id,
      isOwner: Boolean(user.isOwner),
      search: query.search,
      status: query.status,
      stockStatus: query.stockStatus,
      settlementStatus: query.settlementStatus,
      supplierId: query.supplierId,
      fromDate: query.fromDate,
      toDate: query.toDate,
      limit: query.limit,
      offset,
      sortBy: query.sortBy,
      sortOrder: query.sortOrder,
    });

    const totalPages = totalCount === 0 ? 0 : Math.ceil(totalCount / query.limit);

    let itemsByReturnId = null;
    if (query.includeItems && rows.length > 0 && repo.findPurchaseReturnItemsByReturnIds) {
      const returnIds = rows.map((r) => Number(r.id));
      itemsByReturnId = await repo.findPurchaseReturnItemsByReturnIds(pool, returnIds);
    }

    return {
      items: rows.map((row) => {
        const summary = formatPurchaseReturnSummary(row);
        if (!itemsByReturnId) return summary;
        const rowItems = itemsByReturnId.get(Number(row.id)) || [];
        return {
          ...summary,
          items: rowItems.map(formatPurchaseReturnItem),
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

  const listEligiblePurchaseInvoices = async ({ user, accountIds, businessAccountIds = null, query }) => {
    const offset = (query.page - 1) * query.limit;
    const { totalCount, purchases, itemsByPurchaseId } = await repo.listEligiblePurchases(pool, {
      accountIds,
      businessAccountIds,
      userId: user.id,
      isOwner: Boolean(user.isOwner),
      search: query.search,
      supplierId: query.supplierId,
      dateFrom: query.dateFrom || null,
      dateTo: query.dateTo || null,
      status: query.status || null,
      limit: query.limit,
      offset,
    });

    const items = purchases.map((purch) => {
      const rawItems = itemsByPurchaseId.get(Number(purch.id)) || [];
      const grandTotal = Number(purch.grand_total);
      const paidAmount = Number(purch.paid_amount || 0);
      const outstandingAmount = Math.max(0, Number((grandTotal - paidAmount).toFixed(2)));
      return {
        documentId: String(purch.id),
        documentNumber: purch.purchase_no,
        returnType: 'purchase',
        branchId: String(purch.business_account_id),
        branchName: purch.branch_name,
        documentDate: toIsoDateTimestamp(purch.purchase_date),
        documentStatus: purch.status,
        grandTotal,
        paidAmount,
        outstandingAmount,
        party: {
          partyId: String(purch.supplier_id),
          name: purch.supplier_name,
          phone: purch.supplier_phone || null,
          email: purch.supplier_email || null,
          address: purch.supplier_address || null,
          gstNumber: purch.supplier_gstin || null,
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
            unitCostPaise: unitPricePaise,
            rate: Number(line.rate),
            gstRate: Number(line.gst_rate),
            lineTotal: Number(line.line_total),
          };
        }),
      };
    });

    const dummyDocs = getDummyEligiblePurchaseInvoices({
      accountIds,
      search: query.search,
      supplierId: query.supplierId,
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

  const getPurchaseReturnById = async ({ user, accountIds, returnId }) => {
    const record = await repo.findPurchaseReturnDetailById(pool, {
      returnId,
      accountIds,
      userId: user.id,
      isOwner: Boolean(user.isOwner),
    });
    if (!record) {
      throw ApiError.notFound(`Purchase return ${returnId} not found`);
    }
    return formatPurchaseReturnRecord(record);
  };

  const getPurchaseReturnStockAdjustments = async ({ user, accountIds, returnId }) => {
    const rows = await repo.findPurchaseReturnStockAdjustments(pool, {
      returnId,
      accountIds,
      userId: user.id,
      isOwner: Boolean(user.isOwner),
    });
    if (!rows) {
      throw ApiError.notFound(`Purchase return ${returnId} not found`);
    }
    return rows.map((row) => ({
      adjustmentId: String(row.id),
      returnId: String(row.ref_id),
      returnItemId: String(row.purchase_return_item_id || row.ref_id),
      returnType: 'purchase',
      productId: String(row.product_id),
      productName: row.product_name,
      branchId: String(row.business_account_id),
      direction: 'stockOut',
      condition: row.condition === 'damaged' ? 'damaged' : 'resalable',
      quantityMillis: Math.abs(toMillis(row.quantity)),
      quantityScaleFactor: QUANTITY_SCALE_FACTOR,
      occurredAt: toIsoTimestamp(row.dispatched_at || row.created_at),
      createdAt: toIsoTimestamp(row.created_at),
      createdBy: row.created_by_name || null,
      reference: row.dispatch_reference || row.notes || null,
    }));
  };

  const getBranchStockBalances = async ({ accountIds, branchId }) => {
    if (!accountIds.includes(Number(branchId))) {
      throw ApiError.forbidden('You do not have access to this account');
    }
    const rows = await repo.findBranchStockBalances(pool, branchId);
    const balances = {};
    for (const row of rows) {
      const pid = String(row.product_id);
      if (!balances[pid]) {
        balances[pid] = { resalable: 0, damaged: 0 };
      }
      const cond = row.condition === 'damaged' ? 'damaged' : 'resalable';
      balances[pid][cond] = toMillis(row.quantity);
    }
    return balances;
  };

  return {
    listPurchaseReturns,
    listEligiblePurchaseInvoices,
    getPurchaseReturnById,
    getPurchaseReturnStockAdjustments,
    getBranchStockBalances,
    createPurchaseReturn,
    approvePurchaseReturn,
    rejectPurchaseReturn,
    cancelPurchaseReturn,
    preparePurchaseReturnDispatch,
    dispatchPurchaseReturn,
    settlePurchaseReturn,
    completePurchaseReturn,
  };
};

const defaultService = createPurchaseReturnService();

module.exports = {
  ...defaultService,
  createPurchaseReturnService,
  formatPurchaseReturnRecord,
  formatPurchaseReturnSummary,
  formatPurchaseSettlementRecord,
};
