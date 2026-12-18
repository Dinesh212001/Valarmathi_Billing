const PURCHASE_RETURN_SORT_COLUMNS = {
  createdAt: 'pr.created_at',
  returnDate: 'pr.return_date',
  returnNumber: 'pr.return_no',
  totalAmount: 'pr.total_amount',
  status: 'pr.status',
};

exports.listPurchaseReturns = async (
  queryable,
  {
    accountIds,
    userId,
    isOwner,
    search,
    status,
    stockStatus,
    settlementStatus,
    supplierId,
    fromDate,
    toDate,
    limit,
    offset,
    sortBy,
    sortOrder,
  }
) => {
  const sortExpr = PURCHASE_RETURN_SORT_COLUMNS[sortBy] || 'pr.created_at';
  const dir = sortOrder === 'ASC' ? 'ASC' : 'DESC';

  const params = [
    accountIds,
    Boolean(isOwner),
    userId,
    search,
    status,
    stockStatus,
    settlementStatus,
    supplierId,
    fromDate,
    toDate,
  ];

  const whereClause = `
    WHERE pr.business_account_id = ANY($1)
      AND ($2::boolean = TRUE OR EXISTS (
        SELECT 1 FROM user_business_accounts uba
         WHERE uba.user_id = $3 AND uba.business_account_id = pr.business_account_id
      ))
      AND ($4::text IS NULL OR pr.return_no ILIKE '%' || $4 || '%' OR sp.name ILIKE '%' || $4 || '%' OR p.purchase_no ILIKE '%' || $4 || '%')
      AND ($5::text IS NULL OR pr.status = $5)
      AND ($6::text IS NULL OR pr.stock_status = $6)
      AND ($7::text IS NULL OR pr.settlement_status = $7)
      AND ($8::bigint IS NULL OR pr.supplier_id = $8)
      AND ($9::date IS NULL OR pr.return_date >= $9)
      AND ($10::date IS NULL OR pr.return_date <= $10)
  `;

  const [countRes, rowsRes] = await Promise.all([
    queryable.query(
      `SELECT COUNT(*)::int AS total_count
         FROM purchase_returns pr
         JOIN purchases p ON p.id = pr.purchase_id
         JOIN suppliers sp ON sp.id = pr.supplier_id
         ${whereClause}`,
      params
    ),
    queryable.query(
      `SELECT pr.id,
              pr.return_no,
              pr.purchase_id,
              p.purchase_no,
              pr.business_account_id,
              b.display_name AS branch_name,
              pr.supplier_id,
              sp.name AS supplier_name,
              sp.phone AS supplier_phone,
              pr.return_date,
              pr.reason,
              pr.status,
              pr.approval_status,
              pr.stock_status,
              pr.settlement_status,
              pr.taxable_value,
              pr.gst_amount,
              pr.total_amount,
              pr.created_at,
              pr.updated_at,
              pr.approved_at,
              pr.rejected_at,
              pr.cancelled_at,
              pr.dispatched_at,
              pr.completed_at,
              u.full_name AS created_by_name,
              COALESCE(agg.item_count, 0)::int AS item_count,
              COALESCE(agg.total_requested_qty, 0) AS total_requested_qty,
              COALESCE(agg.total_approved_qty, 0) AS total_approved_qty
         FROM purchase_returns pr
         JOIN purchases p ON p.id = pr.purchase_id
         JOIN business_accounts b ON b.id = pr.business_account_id
         JOIN suppliers sp ON sp.id = pr.supplier_id
         LEFT JOIN users u ON u.id = pr.created_by
         LEFT JOIN (
           SELECT purchase_return_id,
                  COUNT(*)::int AS item_count,
                  COALESCE(SUM(requested_quantity), 0) AS total_requested_qty,
                  COALESCE(SUM(approved_quantity), 0) AS total_approved_qty
             FROM purchase_return_items
            GROUP BY purchase_return_id
         ) agg ON agg.purchase_return_id = pr.id
         ${whereClause}
        ORDER BY ${sortExpr} ${dir}, pr.id ${dir}
        LIMIT $11 OFFSET $12`,
      [...params, limit, offset]
    ),
  ]);

  return {
    totalCount: countRes.rows[0] ? Number(countRes.rows[0].total_count) : 0,
    rows: rowsRes.rows,
  };
};

exports.findPurchaseByIdForUpdate = async (client, purchaseId) => {
  const { rows } = await client.query(
    `SELECT p.id, p.business_account_id, p.purchase_no, p.supplier_id,
            p.status, p.taxable_value, p.cgst_amount, p.sgst_amount, p.igst_amount, p.grand_total
       FROM purchases p
      WHERE p.id = $1
      FOR UPDATE`,
    [purchaseId]
  );
  return rows[0] || null;
};

exports.findPurchaseItemsByPurchaseId = async (client, purchaseId) => {
  const { rows } = await client.query(
    `SELECT pi.id, pi.purchase_id, pi.product_id, pi.quantity, pi.rate, pi.gst_rate,
            pi.taxable_value, pi.gst_amount, pi.line_total,
            prod.name AS product_name, prod.unit AS unit
       FROM purchase_items pi
       JOIN products prod ON prod.id = pi.product_id
      WHERE pi.purchase_id = $1
      ORDER BY pi.line_no, pi.id`,
    [purchaseId]
  );
  return rows;
};

exports.getReservedPurchaseQuantitiesByItem = async (client, purchaseId, excludeReturnId = null) => {
  const { rows } = await client.query(
    `SELECT pri.purchase_item_id,
            COALESCE(SUM(
              CASE
                WHEN pr.status = 'pending' THEN pri.requested_quantity
                WHEN pr.status IN ('approved', 'completed') THEN pri.approved_quantity
                ELSE 0
              END
            ), 0) AS reserved_qty
       FROM purchase_return_items pri
       JOIN purchase_returns pr ON pr.id = pri.purchase_return_id
      WHERE pr.purchase_id = $1
        AND pr.status IN ('pending', 'approved', 'completed')
        AND ($2::bigint IS NULL OR pr.id <> $2)
      GROUP BY pri.purchase_item_id`,
    [purchaseId, excludeReturnId]
  );
  const map = new Map();
  for (const row of rows) {
    map.set(Number(row.purchase_item_id), Number(row.reserved_qty));
  }
  return map;
};

exports.getPreviouslyApprovedPurchaseItemsByPurchaseId = async (
  client,
  purchaseId,
  excludeReturnId
) => {
  const { rows } = await client.query(
    `SELECT pri.purchase_item_id,
            pri.approved_quantity
       FROM purchase_return_items pri
       JOIN purchase_returns pr ON pr.id = pri.purchase_return_id
      WHERE pr.purchase_id = $1
        AND pr.id <> $2
        AND pr.status IN ('approved', 'completed')
        AND pri.approved_quantity > 0
      ORDER BY pr.id ASC, pri.id ASC`,
    [purchaseId, excludeReturnId]
  );
  const map = new Map();
  for (const row of rows) {
    const key = Number(row.purchase_item_id);
    if (!map.has(key)) map.set(key, []);
    map.get(key).push({ approvedQuantity: Number(row.approved_quantity) });
  }
  return map;
};

exports.insertPurchaseReturn = async (client, data) => {
  const { rows } = await client.query(
    `INSERT INTO purchase_returns (
       business_account_id, sequence_id, seq_no, return_no, fiscal_year,
       purchase_id, supplier_id, return_date, reason, notes,
       preferred_settlement_method, taxable_value, gst_amount, total_amount,
       status, approval_status, stock_status, settlement_status,
       client_request_id, created_by
     ) VALUES (
       $1, $2, $3, $4, $5,
       $6, $7, $8, $9, $10,
       $11, $12, $13, $14,
       'pending', 'pending', 'pending', 'pending',
       $15, $16
     )
     RETURNING id`,
    [
      data.businessAccountId,
      data.sequenceId,
      data.seqNo,
      data.returnNo,
      data.fiscalYear,
      data.purchaseId,
      data.supplierId,
      data.returnDate,
      data.reason,
      data.notes,
      data.preferredSettlementMethod,
      data.taxableValue,
      data.gstAmount,
      data.totalAmount,
      data.clientRequestId,
      data.createdBy,
    ]
  );
  return Number(rows[0].id);
};

exports.insertPurchaseReturnItems = async (client, purchaseReturnId, items) => {
  for (const item of items) {
    await client.query(
      `INSERT INTO purchase_return_items (
         purchase_return_id, purchase_item_id, product_id,
         quantity, requested_quantity, approved_quantity,
         resalable_quantity, damaged_quantity, is_condition_inspected,
         rate, gst_rate, line_total
       ) VALUES (
         $1, $2, $3,
         $4, $5, 0,
         0, 0, FALSE,
         $6, $7, $8
       )`,
      [
        purchaseReturnId,
        item.purchaseItemId,
        item.productId,
        item.requestedQuantity,
        item.requestedQuantity,
        item.rate,
        item.gstRate,
        item.lineTotal,
      ]
    );
  }
};

exports.insertPurchaseReturnHistory = async (client, entry) => {
  await client.query(
    `INSERT INTO return_history (
       return_type, purchase_return_id, event_type, actor_id, actor_name, note
     ) VALUES ('purchase', $1, $2, $3, $4, $5)`,
    [entry.purchaseReturnId, entry.eventType, entry.actorId, entry.actorName, entry.note || null]
  );
};

exports.findPurchaseReturnByClientRequestId = async (client, clientRequestId) => {
  const { rows } = await client.query(
    `SELECT id FROM purchase_returns WHERE client_request_id = $1`,
    [clientRequestId]
  );
  if (rows.length === 0) return null;
  return exports.findPurchaseReturnById(client, Number(rows[0].id));
};

exports.lockPurchaseReturnForUpdate = async (client, returnId) => {
  const { rows } = await client.query(
    `SELECT * FROM purchase_returns WHERE id = $1 FOR UPDATE`,
    [returnId]
  );
  return rows[0] || null;
};

exports.lockPurchaseReturnItems = async (client, purchaseReturnId) => {
  const { rows } = await client.query(
    `SELECT pri.*, prod.name AS product_name
       FROM purchase_return_items pri
       JOIN products prod ON prod.id = pri.product_id
      WHERE pri.purchase_return_id = $1
      ORDER BY pri.id
      FOR UPDATE OF pri`,
    [purchaseReturnId]
  );
  return rows;
};

exports.updatePurchaseReturnItemApproval = async (client, item) => {
  await client.query(
    `UPDATE purchase_return_items
        SET approved_quantity = $2,
            resalable_quantity = $3,
            damaged_quantity = $4,
            is_condition_inspected = $5,
            inspection_notes = $6,
            line_total = $7
      WHERE id = $1`,
    [
      item.returnItemId,
      item.approvedQuantity,
      item.resalableQuantity,
      item.damagedQuantity,
      item.isConditionInspected,
      item.inspectionNotes,
      item.lineTotal,
    ]
  );
};

exports.updatePurchaseReturnApproval = async (client, data) => {
  await client.query(
    `UPDATE purchase_returns
        SET status = 'approved',
            approval_status = 'approved',
            stock_status = 'pending',
            settlement_status = 'pending',
            approved_by = $2,
            approved_at = now(),
            notes = COALESCE($3, notes),
            taxable_value = $4,
            gst_amount = $5,
            total_amount = $6
      WHERE id = $1`,
    [
      data.purchaseReturnId,
      data.approvedBy,
      data.notes,
      data.taxableValue,
      data.gstAmount,
      data.totalAmount,
    ]
  );
};

exports.updatePurchaseReturnRejection = async (client, data) => {
  await client.query(
    `UPDATE purchase_returns
        SET status = 'rejected',
            approval_status = 'rejected',
            stock_status = 'cancelled',
            settlement_status = 'cancelled',
            rejected_by = $2,
            rejected_at = now(),
            rejection_reason = $3
      WHERE id = $1`,
    [data.purchaseReturnId, data.rejectedBy, data.rejectionReason]
  );
};

exports.updatePurchaseReturnCancellation = async (client, data) => {
  await client.query(
    `UPDATE purchase_returns
        SET status = 'cancelled',
            approval_status = 'cancelled',
            stock_status = 'cancelled',
            settlement_status = 'cancelled',
            cancelled_by = $2,
            cancelled_at = now(),
            cancel_reason = $3
      WHERE id = $1`,
    [data.purchaseReturnId, data.cancelledBy, data.cancellationReason]
  );
};

exports.updatePurchaseReturnPrepareDispatch = async (client, data) => {
  await client.query(
    `UPDATE purchase_returns
        SET stock_status = 'ready',
            prepared_by = $2,
            prepared_at = now(),
            dispatch_carrier = COALESCE($3, dispatch_carrier),
            dispatch_reference = COALESCE($4, dispatch_reference),
            dispatch_notes = COALESCE($5, dispatch_notes)
      WHERE id = $1`,
    [
      data.purchaseReturnId,
      data.preparedBy,
      data.dispatchCarrier,
      data.dispatchReference,
      data.notes,
    ]
  );
};

exports.updatePurchaseReturnDispatched = async (client, data) => {
  await client.query(
    `UPDATE purchase_returns
        SET stock_status = 'completed',
            dispatched_by = $2,
            dispatched_at = now(),
            dispatch_carrier = COALESCE($3, dispatch_carrier),
            dispatch_reference = COALESCE($4, dispatch_reference)
      WHERE id = $1`,
    [
      data.purchaseReturnId,
      data.dispatchedBy,
      data.dispatchCarrier,
      data.dispatchReference,
    ]
  );
};

exports.hasPurchaseReturnStockMovements = async (client, purchaseReturnId) => {
  const { rows } = await client.query(
    `SELECT 1 FROM (
       SELECT 1 FROM stock_movements
        WHERE ref_type = 'purchase_return' AND ref_id = $1
       UNION ALL
       SELECT 1 FROM damaged_stock_movements
        WHERE ref_type = 'purchase_return' AND ref_id = $1
     ) x LIMIT 1`,
    [purchaseReturnId]
  );
  return rows.length > 0;
};

exports.hasPurchaseReturnSettlements = async (client, purchaseReturnId) => {
  const { rows } = await client.query(
    `SELECT 1 FROM return_settlements
      WHERE return_type = 'purchase' AND purchase_return_id = $1
      LIMIT 1`,
    [purchaseReturnId]
  );
  return rows.length > 0;
};

exports.hasAccountStockRecord = async (client, businessAccountId, productId) => {
  const { rowCount } = await client.query(
    `SELECT 1 FROM account_stock
      WHERE business_account_id = $1 AND product_id = $2
      LIMIT 1`,
    [businessAccountId, productId]
  );
  return rowCount > 0;
};

exports.incrementPurchaseItemReturnedQuantity = async (
  client,
  purchaseItemId,
  deltaQuantity
) => {
  await client.query(
    `UPDATE purchase_items
        SET returned_quantity = LEAST(quantity, returned_quantity + $2)
      WHERE id = $1`,
    [purchaseItemId, deltaQuantity]
  );
};

// Resalable -> stock_movements (account_stock.quantity)
// Damaged   -> damaged_stock_movements (account_stock.damaged_quantity)
exports.insertPurchaseStockMovement = async (client, data) => {
  if (data.condition === 'damaged') {
    await client.query(
      `INSERT INTO damaged_stock_movements (
         business_account_id, product_id, movement_type, quantity,
         ref_type, ref_id, notes, created_by
       ) VALUES ($1, $2, 'purchase_return_damaged_out', $3, $4, $5, $6, $7)`,
      [
        data.businessAccountId ?? data.branchId,
        data.productId,
        data.quantity,
        data.refType,
        data.refId,
        data.notes || null,
        data.createdBy,
      ]
    );
    return;
  }
  await client.query(
    `INSERT INTO stock_movements (
       business_account_id, product_id, movement_type, quantity,
       ref_type, ref_id, purchase_return_item_id, notes, created_by
     ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)`,
    [
      data.businessAccountId ?? data.branchId,
      data.productId,
      data.movementType,
      data.quantity,
      data.refType,
      data.refId,
      data.purchaseReturnItemId,
      data.notes || null,
      data.createdBy,
    ]
  );
};

exports.findPurchaseReturnSettlements = async (client, purchaseReturnId) => {
  const { rows } = await client.query(
    `SELECT rs.*, u.full_name AS recorded_by_name
       FROM return_settlements rs
       LEFT JOIN users u ON u.id = rs.recorded_by
      WHERE rs.return_type = 'purchase' AND rs.purchase_return_id = $1
      ORDER BY rs.settled_at ASC, rs.id ASC`,
    [purchaseReturnId]
  );
  return rows;
};

exports.findPurchaseSettlementByClientRequestId = async (client, purchaseReturnId, clientRequestId) => {
  const { rows } = await client.query(
    `SELECT rs.*, u.full_name AS recorded_by_name
       FROM return_settlements rs
       LEFT JOIN users u ON u.id = rs.recorded_by
      WHERE rs.return_type = 'purchase'
        AND rs.purchase_return_id = $1
        AND rs.client_request_id = $2`,
    [purchaseReturnId, clientRequestId]
  );
  return rows[0] || null;
};

exports.insertPurchaseReturnSettlement = async (client, data) => {
  const { rows } = await client.query(
    `INSERT INTO return_settlements (
       return_type, purchase_return_id, method, amount,
       reference_number, notes, client_request_id, recorded_by
     ) VALUES ('purchase', $1, $2, $3, $4, $5, $6, $7)
     RETURNING id`,
    [
      data.purchaseReturnId,
      data.method,
      data.amount,
      data.referenceNumber || null,
      data.notes || null,
      data.clientRequestId || null,
      data.recordedBy,
    ]
  );
  return Number(rows[0].id);
};

exports.updatePurchaseReturnSettlementStatus = async (client, purchaseReturnId, settlementStatus) => {
  await client.query(
    `UPDATE purchase_returns
        SET settlement_status = $2
      WHERE id = $1`,
    [purchaseReturnId, settlementStatus]
  );
};

exports.updatePurchaseReturnCompletion = async (client, purchaseReturnId) => {
  await client.query(
    `UPDATE purchase_returns
        SET status = 'completed',
            completed_at = now()
      WHERE id = $1`,
    [purchaseReturnId]
  );
};

exports.listEligiblePurchases = async (
  queryable,
  {
    accountIds,
    businessAccountIds = null,
    userId,
    isOwner,
    search,
    supplierId,
    dateFrom = null,
    dateTo = null,
    status = null,
    limit,
    offset,
  }
) => {
  if (status && status.toLowerCase() !== 'received') {
    return { totalCount: 0, purchases: [], itemsByPurchaseId: new Map() };
  }

  const hasAccountFilter =
    Array.isArray(businessAccountIds) && businessAccountIds.length > 0;
  const params = [
    accountIds,
    Boolean(isOwner),
    userId,
    search,
    supplierId,
    dateFrom,
    dateTo,
    hasAccountFilter ? businessAccountIds : null,
  ];

  const whereClause = `
    WHERE p.business_account_id = ANY($1)
      AND p.status = 'received'
      AND ($8::bigint[] IS NULL OR p.business_account_id = ANY($8))
      AND ($2::boolean = TRUE OR EXISTS (
        SELECT 1 FROM user_business_accounts uba
         WHERE uba.user_id = $3 AND uba.business_account_id = p.business_account_id
      ))
      AND ($4::text IS NULL OR p.purchase_no ILIKE '%' || $4 || '%' OR sp.name ILIKE '%' || $4 || '%' OR COALESCE(p.supplier_invoice_no, '') ILIKE '%' || $4 || '%')
      AND ($5::bigint IS NULL OR p.supplier_id = $5)
      AND ($6::date IS NULL OR p.purchase_date >= $6::date)
      AND ($7::date IS NULL OR p.purchase_date <= $7::date)
      AND EXISTS (
        SELECT 1
          FROM purchase_items pi
          LEFT JOIN (
            SELECT pri.purchase_item_id,
                   COALESCE(SUM(
                     CASE
                       WHEN pr.status = 'pending' THEN pri.requested_quantity
                       WHEN pr.status IN ('approved', 'completed') THEN pri.approved_quantity
                       ELSE 0
                     END
                   ), 0) AS reserved_qty
              FROM purchase_return_items pri
              JOIN purchase_returns pr ON pr.id = pri.purchase_return_id
             WHERE pr.status IN ('pending', 'approved', 'completed')
             GROUP BY pri.purchase_item_id
          ) res ON res.purchase_item_id = pi.id
         WHERE pi.purchase_id = p.id
           AND pi.quantity > COALESCE(res.reserved_qty, 0)
      )
  `;

  const [countRes, headerRes] = await Promise.all([
    queryable.query(
      `SELECT COUNT(*)::int AS total_count
         FROM purchases p
         JOIN suppliers sp ON sp.id = p.supplier_id
         ${whereClause}`,
      params
    ),
    queryable.query(
      `SELECT p.id,
              p.purchase_no,
              p.supplier_invoice_no,
              p.business_account_id,
              b.display_name AS branch_name,
              p.purchase_date,
              p.status,
              p.grand_total,
              COALESCE(p.amount_paid, 0)::numeric(14,2) AS paid_amount,
              p.supplier_id,
              sp.name AS supplier_name,
              sp.phone AS supplier_phone,
              sp.email AS supplier_email,
              sp.address_line AS supplier_address,
              sp.gstin AS supplier_gstin
         FROM purchases p
         JOIN business_accounts b ON b.id = p.business_account_id
         JOIN suppliers sp ON sp.id = p.supplier_id
         ${whereClause}
        ORDER BY p.purchase_date DESC, p.id DESC
        LIMIT $9 OFFSET $10`,
      [...params, limit, offset]
    ),
  ]);

  const totalCount = countRes.rows[0] ? Number(countRes.rows[0].total_count) : 0;
  if (headerRes.rows.length === 0) {
    return { totalCount, purchases: [], itemsByPurchaseId: new Map() };
  }

  const purchaseIds = headerRes.rows.map((r) => Number(r.id));
  const itemsRes = await queryable.query(
    `SELECT pi.id,
            pi.purchase_id,
            pi.product_id,
            pi.quantity AS original_quantity,
            pi.rate,
            pi.gst_rate,
            pi.line_total,
            prod.code AS product_code,
            prod.name AS product_name,
            prod.unit AS unit,
            COALESCE(res.reserved_qty, 0) AS reserved_qty
       FROM purchase_items pi
       JOIN products prod ON prod.id = pi.product_id
       LEFT JOIN (
         SELECT pri.purchase_item_id,
                COALESCE(SUM(
                  CASE
                    WHEN pr.status = 'pending' THEN pri.requested_quantity
                    WHEN pr.status IN ('approved', 'completed') THEN pri.approved_quantity
                    ELSE 0
                  END
                ), 0) AS reserved_qty
           FROM purchase_return_items pri
           JOIN purchase_returns pr ON pr.id = pri.purchase_return_id
          WHERE pr.status IN ('pending', 'approved', 'completed')
          GROUP BY pri.purchase_item_id
       ) res ON res.purchase_item_id = pi.id
      WHERE pi.purchase_id = ANY($1)
      ORDER BY pi.purchase_id ASC, pi.line_no ASC, pi.id ASC`,
    [purchaseIds]
  );

  const itemsByPurchaseId = new Map();
  for (const row of itemsRes.rows) {
    const key = Number(row.purchase_id);
    if (!itemsByPurchaseId.has(key)) itemsByPurchaseId.set(key, []);
    itemsByPurchaseId.get(key).push(row);
  }

  return {
    totalCount,
    purchases: headerRes.rows,
    itemsByPurchaseId,
  };
};

exports.findPurchaseReturnDetailById = async (
  queryable,
  { returnId, accountIds, userId, isOwner }
) => {
  const { rows: headerRows } = await queryable.query(
    `SELECT pr.id,
            pr.business_account_id,
            pr.purchase_id,
            pr.supplier_id,
            pr.return_no,
            pr.fiscal_year,
            pr.return_date,
            pr.reason,
            pr.notes,
            pr.preferred_settlement_method,
            pr.taxable_value,
            pr.gst_amount,
            pr.total_amount,
            pr.status,
            pr.approval_status,
            pr.stock_status,
            pr.settlement_status,
            pr.client_request_id,
            pr.rejection_reason,
            pr.cancel_reason,
            pr.dispatch_carrier,
            pr.dispatch_reference,
            pr.dispatch_notes,
            pr.created_at,
            pr.updated_at,
            pr.approved_at,
            pr.rejected_at,
            pr.cancelled_at,
            pr.prepared_at,
            pr.dispatched_at,
            pr.completed_at,
            p.purchase_no,
            b.display_name AS branch_name,
            sp.name AS supplier_name,
            sp.phone AS supplier_phone,
            u.full_name AS created_by_name,
            ua.full_name AS approved_by_name,
            ur.full_name AS rejected_by_name,
            uc.full_name AS cancelled_by_name,
            uprep.full_name AS prepared_by_name,
            udisp.full_name AS dispatched_by_name
       FROM purchase_returns pr
       JOIN purchases p ON p.id = pr.purchase_id
       JOIN business_accounts b ON b.id = pr.business_account_id
       JOIN suppliers sp ON sp.id = pr.supplier_id
       LEFT JOIN users u ON u.id = pr.created_by
       LEFT JOIN users ua ON ua.id = pr.approved_by
       LEFT JOIN users ur ON ur.id = pr.rejected_by
       LEFT JOIN users uc ON uc.id = pr.cancelled_by
       LEFT JOIN users uprep ON uprep.id = pr.prepared_by
       LEFT JOIN users udisp ON udisp.id = pr.dispatched_by
      WHERE pr.id = $1
        AND pr.business_account_id = ANY($2)
        AND ($3::boolean = TRUE OR EXISTS (
          SELECT 1 FROM user_business_accounts uba
           WHERE uba.user_id = $4 AND uba.business_account_id = pr.business_account_id
        ))`,
    [returnId, accountIds, Boolean(isOwner), userId]
  );
  if (headerRows.length === 0) return null;

  const [itemRes, historyRes, settlementRes] = await Promise.all([
    queryable.query(
      `SELECT pri.id,
              pri.purchase_item_id,
              pri.product_id,
              pri.quantity,
              pri.requested_quantity,
              pri.approved_quantity,
              pri.resalable_quantity,
              pri.damaged_quantity,
              pri.is_condition_inspected,
              pri.inspection_notes,
              pri.rate,
              pri.gst_rate,
              pri.line_total,
              prod.code AS product_code,
              prod.name AS product_name,
              prod.unit AS unit,
              pi.quantity AS purchase_item_quantity,
              pi.line_total AS purchase_item_line_total
         FROM purchase_return_items pri
         JOIN products prod ON prod.id = pri.product_id
         LEFT JOIN purchase_items pi ON pi.id = pri.purchase_item_id
        WHERE pri.purchase_return_id = $1
        ORDER BY pri.id ASC`,
      [returnId]
    ),
    queryable.query(
      `SELECT id, event_type, actor_name, note, occurred_at
         FROM return_history
        WHERE return_type = 'purchase' AND purchase_return_id = $1
        ORDER BY occurred_at ASC, id ASC`,
      [returnId]
    ),
    queryable.query(
      `SELECT rs.id,
              rs.return_type,
              rs.purchase_return_id,
              rs.method,
              rs.amount,
              rs.reference_number,
              rs.notes,
              rs.client_request_id,
              rs.settled_at,
              rs.created_at,
              u.full_name AS recorded_by_name
         FROM return_settlements rs
         LEFT JOIN users u ON u.id = rs.recorded_by
        WHERE rs.return_type = 'purchase' AND rs.purchase_return_id = $1
        ORDER BY rs.settled_at ASC, rs.id ASC`,
      [returnId]
    ),
  ]);

  return {
    header: headerRows[0],
    items: itemRes.rows,
    history: historyRes.rows,
    settlements: settlementRes.rows,
  };
};

exports.findPurchaseReturnById = async (client, returnId) => {
  const { rows: headerRows } = await client.query(
    `SELECT pr.*,
            p.purchase_no,
            b.display_name AS branch_name,
            sp.name AS supplier_name,
            sp.phone AS supplier_phone,
            u.full_name AS created_by_name,
            ua.full_name AS approved_by_name,
            ur.full_name AS rejected_by_name,
            uc.full_name AS cancelled_by_name,
            uprep.full_name AS prepared_by_name,
            udisp.full_name AS dispatched_by_name
       FROM purchase_returns pr
       JOIN purchases p ON p.id = pr.purchase_id
       JOIN business_accounts b ON b.id = pr.business_account_id
       JOIN suppliers sp ON sp.id = pr.supplier_id
       LEFT JOIN users u ON u.id = pr.created_by
       LEFT JOIN users ua ON ua.id = pr.approved_by
       LEFT JOIN users ur ON ur.id = pr.rejected_by
       LEFT JOIN users uc ON uc.id = pr.cancelled_by
       LEFT JOIN users uprep ON uprep.id = pr.prepared_by
       LEFT JOIN users udisp ON udisp.id = pr.dispatched_by
      WHERE pr.id = $1`,
    [returnId]
  );
  if (headerRows.length === 0) return null;

  const { rows: itemRows } = await client.query(
    `SELECT pri.*,
            prod.code AS product_code,
            prod.name AS product_name,
            prod.unit AS unit,
            pi.quantity AS purchase_item_quantity,
            pi.line_total AS purchase_item_line_total
       FROM purchase_return_items pri
       JOIN products prod ON prod.id = pri.product_id
       LEFT JOIN purchase_items pi ON pi.id = pri.purchase_item_id
      WHERE pri.purchase_return_id = $1
      ORDER BY pri.id`,
    [returnId]
  );

  const { rows: historyRows } = await client.query(
    `SELECT id, event_type, actor_name, note, occurred_at
       FROM return_history
      WHERE return_type = 'purchase' AND purchase_return_id = $1
      ORDER BY id`,
    [returnId]
  );

  const { rows: settlementRows } = await client.query(
    `SELECT rs.*, u.full_name AS recorded_by_name
       FROM return_settlements rs
       LEFT JOIN users u ON u.id = rs.recorded_by
      WHERE rs.return_type = 'purchase' AND rs.purchase_return_id = $1
      ORDER BY rs.id`,
    [returnId]
  );

  return {
    header: headerRows[0],
    items: itemRows,
    history: historyRows,
    settlements: settlementRows,
  };
};

exports.findPurchaseReturnItemsByReturnIds = async (queryable, returnIds) => {
  if (!Array.isArray(returnIds) || returnIds.length === 0) {
    return new Map();
  }
  const { rows } = await queryable.query(
    `SELECT pri.id,
            pri.purchase_return_id,
            pri.purchase_item_id,
            pri.product_id,
            pri.quantity,
            pri.requested_quantity,
            pri.approved_quantity,
            pri.resalable_quantity,
            pri.damaged_quantity,
            pri.is_condition_inspected,
            pri.inspection_notes,
            pri.rate,
            pri.gst_rate,
            pri.line_total,
            prod.code AS product_code,
            prod.name AS product_name,
            prod.unit AS unit,
            pi.quantity AS purchase_item_quantity,
            pi.line_total AS purchase_item_line_total
       FROM purchase_return_items pri
       JOIN products prod ON prod.id = pri.product_id
       LEFT JOIN purchase_items pi ON pi.id = pri.purchase_item_id
      WHERE pri.purchase_return_id = ANY($1)
      ORDER BY pri.purchase_return_id ASC, pri.id ASC`,
    [returnIds]
  );

  const map = new Map();
  for (const row of rows) {
    const key = Number(row.purchase_return_id);
    if (!map.has(key)) map.set(key, []);
    map.get(key).push(row);
  }
  return map;
};

exports.findPurchaseReturnStockAdjustments = async (
  queryable,
  { returnId, accountIds, userId, isOwner }
) => {
  const { rows: prRows } = await queryable.query(
    `SELECT pr.id
       FROM purchase_returns pr
      WHERE pr.id = $1
        AND pr.business_account_id = ANY($2)
        AND ($3::boolean = TRUE OR EXISTS (
          SELECT 1 FROM user_business_accounts uba
           WHERE uba.user_id = $4 AND uba.business_account_id = pr.business_account_id
        ))`,
    [returnId, accountIds, Boolean(isOwner), userId]
  );
  if (prRows.length === 0) return null;

  const { rows } = await queryable.query(
    `WITH sm AS (
       SELECT id, business_account_id, product_id, movement_type, quantity,
              'resalable'::text AS condition, ref_type, ref_id, purchase_return_item_id,
              notes, created_by, created_at
         FROM stock_movements
        WHERE ref_type = 'purchase_return' AND ref_id = $1
       UNION ALL
       SELECT id + 1000000000, business_account_id, product_id, movement_type, quantity,
              'damaged'::text, ref_type, ref_id, NULL::bigint,
              notes, created_by, created_at
         FROM damaged_stock_movements
        WHERE ref_type = 'purchase_return' AND ref_id = $1
     )
     SELECT sm.id,
            sm.business_account_id,
            sm.product_id,
            sm.movement_type,
            sm.quantity,
            sm.condition,
            sm.ref_id,
            sm.purchase_return_item_id,
            sm.notes,
            sm.created_at,
            prod.name AS product_name,
            u.full_name AS created_by_name,
            pr.dispatched_at,
            pr.dispatch_reference
       FROM sm
       JOIN purchase_returns pr ON pr.id = sm.ref_id
       JOIN products prod ON prod.id = sm.product_id
       LEFT JOIN users u ON u.id = sm.created_by
      WHERE sm.ref_type = 'purchase_return'
        AND sm.ref_id = $1
      ORDER BY sm.id ASC`,
    [returnId]
  );

  return rows;
};

exports.findBranchStockBalances = async (queryable, branchId) => {
  const { rows } = await queryable.query(
    `SELECT product_id, 'resalable'::text AS condition, quantity
       FROM account_stock
      WHERE business_account_id = $1
     UNION ALL
     SELECT product_id, 'damaged'::text, damaged_quantity
       FROM account_stock
      WHERE business_account_id = $1
     ORDER BY product_id ASC, condition ASC`,
    [branchId]
  );
  return rows;
};
