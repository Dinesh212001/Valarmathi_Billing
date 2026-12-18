const db = require('../../config/db');

const SALES_RETURN_SORT_COLUMNS = {
  createdAt: 'sr.created_at',
  returnDate: 'sr.return_date',
  returnNumber: 'sr.return_no',
  totalAmount: 'sr.total_amount',
  status: 'sr.status',
};

exports.listSalesReturns = async (
  queryable,
  {
    accountIds,
    userId,
    isOwner,
    search,
    status,
    stockStatus,
    settlementStatus,
    customerId,
    fromDate,
    toDate,
    limit,
    offset,
    sortBy,
    sortOrder,
  }
) => {
  const sortExpr = SALES_RETURN_SORT_COLUMNS[sortBy] || 'sr.created_at';
  const dir = sortOrder === 'ASC' ? 'ASC' : 'DESC';

  const params = [
    accountIds,
    Boolean(isOwner),
    userId,
    search,
    status,
    stockStatus,
    settlementStatus,
    customerId,
    fromDate,
    toDate,
  ];

  const whereClause = `
    WHERE sr.business_account_id = ANY($1)
      AND ($2::boolean = TRUE OR EXISTS (
        SELECT 1 FROM user_business_accounts uba
         WHERE uba.user_id = $3 AND uba.business_account_id = sr.business_account_id
      ))
      AND ($4::text IS NULL OR sr.return_no ILIKE '%' || $4 || '%' OR pt.name ILIKE '%' || $4 || '%' OR i.invoice_no ILIKE '%' || $4 || '%')
      AND ($5::text IS NULL OR sr.status = $5)
      AND ($6::text IS NULL OR sr.stock_status = $6)
      AND ($7::text IS NULL OR sr.settlement_status = $7)
      AND ($8::bigint IS NULL OR sr.party_id = $8)
      AND ($9::date IS NULL OR sr.return_date >= $9)
      AND ($10::date IS NULL OR sr.return_date <= $10)
  `;

  const [countRes, rowsRes] = await Promise.all([
    queryable.query(
      `SELECT COUNT(*)::int AS total_count
         FROM sales_returns sr
         JOIN invoices i ON i.id = sr.invoice_id
         JOIN parties pt ON pt.id = sr.party_id
         ${whereClause}`,
      params
    ),
    queryable.query(
      `SELECT sr.id,
              sr.return_no,
              sr.invoice_id,
              i.invoice_no,
              sr.business_account_id,
              b.display_name AS branch_name,
              sr.party_id,
              pt.name AS party_name,
              pt.phone AS party_phone,
              sr.return_date,
              sr.reason,
              sr.status,
              sr.approval_status,
              sr.stock_status,
              sr.settlement_status,
              sr.taxable_value,
              sr.gst_amount,
              sr.total_amount,
              sr.created_at,
              sr.updated_at,
              sr.approved_at,
              sr.rejected_at,
              sr.cancelled_at,
              sr.completed_at,
              u.full_name AS created_by_name,
              COALESCE(agg.item_count, 0)::int AS item_count,
              COALESCE(agg.total_requested_qty, 0) AS total_requested_qty,
              COALESCE(agg.total_approved_qty, 0) AS total_approved_qty
         FROM sales_returns sr
         JOIN invoices i ON i.id = sr.invoice_id
         JOIN business_accounts b ON b.id = sr.business_account_id
         JOIN parties pt ON pt.id = sr.party_id
         LEFT JOIN users u ON u.id = sr.created_by
         LEFT JOIN (
           SELECT sales_return_id,
                  COUNT(*)::int AS item_count,
                  COALESCE(SUM(requested_quantity), 0) AS total_requested_qty,
                  COALESCE(SUM(approved_quantity), 0) AS total_approved_qty
             FROM sales_return_items
            GROUP BY sales_return_id
         ) agg ON agg.sales_return_id = sr.id
         ${whereClause}
        ORDER BY ${sortExpr} ${dir}, sr.id ${dir}
        LIMIT $11 OFFSET $12`,
      [...params, limit, offset]
    ),
  ]);

  return {
    totalCount: countRes.rows[0] ? Number(countRes.rows[0].total_count) : 0,
    rows: rowsRes.rows,
  };
};

exports.listCombined = async (accountIds) => {
  const [sales, purchase] = await Promise.all([
    db.query(
      `SELECT sr.id, sr.return_no AS "returnNo", sr.return_date AS "returnDate",
              sr.total_amount AS "totalAmount", sr.status,
              pt.name AS "customerName", b.display_name AS "branchName"
         FROM sales_returns sr
         JOIN parties pt ON pt.id = sr.party_id
         JOIN business_accounts b ON b.id = sr.business_account_id
        WHERE sr.business_account_id = ANY($1)
        ORDER BY sr.id DESC LIMIT 100`,
      [accountIds]
    ),
    db.query(
      `SELECT pr.id, pr.return_no AS "returnNo", pr.return_date AS "returnDate",
              pr.total_amount AS "totalAmount", pr.status,
              s.name AS "supplierName", b.display_name AS "branchName"
         FROM purchase_returns pr
         JOIN suppliers s ON s.id = pr.supplier_id
         JOIN business_accounts b ON b.id = pr.business_account_id
        WHERE pr.business_account_id = ANY($1)
        ORDER BY pr.id DESC LIMIT 100`,
      [accountIds]
    ),
  ]);
  return { salesReturns: sales.rows, purchaseReturns: purchase.rows };
};

exports.hasBusinessAccountAccess = async (client, userId, businessAccountId) => {
  const { rows } = await client.query(
    `SELECT 1 FROM user_business_accounts
      WHERE user_id = $1 AND business_account_id = $2`,
    [userId, businessAccountId]
  );
  return rows.length > 0;
};

exports.lockInvoiceForReturn = async (client, invoiceId) => {
  const { rows } = await client.query(
    `SELECT id, business_account_id, invoice_no, invoice_date,
            party_id, supply_type, status
       FROM invoices
      WHERE id = $1
      FOR UPDATE`,
    [invoiceId]
  );
  return rows[0] || null;
};

exports.lockInvoiceItems = async (client, invoiceId, itemIds) => {
  const { rows } = await client.query(
    `SELECT ii.id, ii.invoice_id, ii.product_id, ii.description, ii.unit,
            ii.quantity, ii.rate, ii.discount_pct, ii.gst_rate,
            ii.taxable_value, ii.cgst_amount, ii.sgst_amount, ii.igst_amount, ii.line_total,
            p.name AS product_name, p.unit AS product_unit
       FROM invoice_items ii
       LEFT JOIN products p ON p.id = ii.product_id
      WHERE ii.invoice_id = $1 AND ii.id = ANY($2)
      FOR UPDATE OF ii`,
    [invoiceId, itemIds]
  );
  return rows;
};

exports.getReservedQuantitiesByInvoiceItemIds = async (
  client,
  invoiceItemIds,
  excludeSalesReturnId = null
) => {
  const { rows } = await client.query(
    `SELECT sri.invoice_item_id,
            COALESCE(
              SUM(
                CASE
                  WHEN sr.status = 'pending' THEN sri.requested_quantity
                  ELSE sri.approved_quantity
                END
              ) FILTER (WHERE sr.status IN ('pending', 'approved', 'completed')),
              0
            ) AS reserved_qty
       FROM sales_return_items sri
       JOIN sales_returns sr ON sr.id = sri.sales_return_id
      WHERE sri.invoice_item_id = ANY($1)
        AND ($2::bigint IS NULL OR sr.id <> $2)
      GROUP BY sri.invoice_item_id`,
    [invoiceItemIds, excludeSalesReturnId]
  );
  const map = new Map();
  for (const row of rows) {
    map.set(Number(row.invoice_item_id), Number(row.reserved_qty));
  }
  return map;
};

exports.getApprovedReturnItemsByInvoiceItemIds = async (
  client,
  invoiceItemIds,
  excludeSalesReturnId = null
) => {
  const { rows } = await client.query(
    `SELECT sri.invoice_item_id,
            sri.approved_quantity,
            sri.line_total
       FROM sales_return_items sri
       JOIN sales_returns sr ON sr.id = sri.sales_return_id
      WHERE sri.invoice_item_id = ANY($1)
        AND sr.status IN ('approved', 'completed')
        AND ($2::bigint IS NULL OR sr.id <> $2)
      ORDER BY sri.id`,
    [invoiceItemIds, excludeSalesReturnId]
  );
  const map = new Map();
  for (const row of rows) {
    const key = Number(row.invoice_item_id);
    if (!map.has(key)) map.set(key, []);
    map.get(key).push({
      approvedQuantity: Number(row.approved_quantity),
      lineTotal: Number(row.line_total),
    });
  }
  return map;
};

exports.nextDocumentNumber = async (client, businessAccountId, docType, fiscalYear) => {
  const { rows } = await client.query(
    `SELECT out_sequence_id, out_seq_no, out_doc_no
       FROM next_document_number($1, $2, $3)`,
    [businessAccountId, docType, fiscalYear]
  );
  return rows[0];
};

exports.insertSalesReturn = async (client, data) => {
  const { rows } = await client.query(
    `INSERT INTO sales_returns (
       business_account_id, sequence_id, seq_no, return_no, fiscal_year,
       invoice_id, party_id, return_date, reason, notes,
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
      data.invoiceId,
      data.partyId,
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

exports.insertSalesReturnItems = async (client, salesReturnId, items) => {
  for (const item of items) {
    await client.query(
      `INSERT INTO sales_return_items (
         sales_return_id, invoice_item_id, product_id,
         quantity, requested_quantity, approved_quantity,
         resalable_quantity, damaged_quantity, is_condition_inspected,
         rate, gst_rate, line_total
       ) VALUES (
         $1, $2, $3,
         $4, $4, 0,
         0, 0, FALSE,
         $5, $6, $7
       )`,
      [
        salesReturnId,
        item.invoiceItemId,
        item.productId,
        item.requestedQuantity,
        item.rate,
        item.gstRate,
        item.lineTotal,
      ]
    );
  }
};

exports.insertReturnHistory = async (client, entry) => {
  await client.query(
    `INSERT INTO return_history (
       return_type, sales_return_id, event_type, actor_id, actor_name, note
     ) VALUES ('sales', $1, $2, $3, $4, $5)`,
    [entry.salesReturnId, entry.eventType, entry.actorId, entry.actorName, entry.note]
  );
};

exports.findSettlementByClientRequestId = async (client, clientRequestId) => {
  const { rows } = await client.query(
    `SELECT rs.*, u.full_name AS recorded_by_name
       FROM return_settlements rs
       LEFT JOIN users u ON u.id = rs.recorded_by
      WHERE rs.client_request_id = $1`,
    [clientRequestId]
  );
  return rows[0] || null;
};

exports.lockSalesReturnSettlements = async (client, salesReturnId) => {
  const { rows } = await client.query(
    `SELECT * FROM return_settlements
      WHERE return_type = 'sales' AND sales_return_id = $1
      ORDER BY id
      FOR UPDATE`,
    [salesReturnId]
  );
  return rows;
};

exports.insertReturnSettlement = async (client, data) => {
  const { rows } = await client.query(
    `INSERT INTO return_settlements (
       return_type, sales_return_id, method, amount,
       reference_number, notes, client_request_id, recorded_by, settled_at
     ) VALUES (
       'sales', $1, $2, $3,
       $4, $5, $6, $7, now()
     )
     RETURNING *`,
    [
      data.salesReturnId,
      data.method,
      data.amount,
      data.referenceNumber,
      data.notes,
      data.clientRequestId,
      data.recordedBy,
    ]
  );
  return rows[0];
};

exports.updateSalesReturnSettlementStatus = async (client, salesReturnId, settlementStatus) => {
  await client.query(
    `UPDATE sales_returns
        SET settlement_status = $2
      WHERE id = $1`,
    [salesReturnId, settlementStatus]
  );
};

exports.updateSalesReturnCompletion = async (client, salesReturnId) => {
  await client.query(
    `UPDATE sales_returns
        SET status = 'completed',
            completed_at = now()
      WHERE id = $1`,
    [salesReturnId]
  );
};

// Resalable -> stock_movements (account_stock.quantity)
// Damaged   -> damaged_stock_movements (account_stock.damaged_quantity)
exports.insertStockMovement = async (client, data) => {
  if (data.condition === 'damaged') {
    await client.query(
      `INSERT INTO damaged_stock_movements (
         business_account_id, product_id, movement_type, quantity,
         ref_type, ref_id, notes, created_by
       ) VALUES ($1, $2, 'sales_return_damaged_in', $3, $4, $5, $6, $7)`,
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
       ref_type, ref_id, sales_return_item_id, notes, created_by
     ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)`,
    [
      data.businessAccountId ?? data.branchId,
      data.productId,
      data.movementType,
      data.quantity,
      data.refType,
      data.refId,
      data.salesReturnItemId,
      data.notes || null,
      data.createdBy,
    ]
  );
};

exports.updateSalesReturnStockReceipt = async (client, data) => {
  await client.query(
    `UPDATE sales_returns
        SET stock_status = 'completed',
            received_by = $2,
            received_at = now(),
            receipt_reference = $3
      WHERE id = $1`,
    [data.salesReturnId, data.receivedBy, data.reference]
  );
};

exports.hasSalesReturnStockMovements = async (client, salesReturnId) => {
  const { rows } = await client.query(
    `SELECT 1 FROM (
       SELECT 1 FROM stock_movements
        WHERE ref_type = 'sales_return' AND ref_id = $1
       UNION ALL
       SELECT 1 FROM damaged_stock_movements
        WHERE ref_type = 'sales_return' AND ref_id = $1
     ) x LIMIT 1`,
    [salesReturnId]
  );
  return rows.length > 0;
};

exports.hasSalesReturnSettlements = async (client, salesReturnId) => {
  const { rows } = await client.query(
    `SELECT 1 FROM return_settlements
      WHERE return_type = 'sales' AND sales_return_id = $1
      LIMIT 1`,
    [salesReturnId]
  );
  return rows.length > 0;
};

exports.updateSalesReturnCancellation = async (client, data) => {
  await client.query(
    `UPDATE sales_returns
        SET status = 'cancelled',
            approval_status = 'cancelled',
            stock_status = 'cancelled',
            settlement_status = 'cancelled',
            cancelled_by = $2,
            cancelled_at = now(),
            cancel_reason = $3
      WHERE id = $1`,
    [data.salesReturnId, data.cancelledBy, data.cancellationReason]
  );
};

exports.updateSalesReturnRejection = async (client, data) => {
  await client.query(
    `UPDATE sales_returns
        SET status = 'rejected',
            approval_status = 'rejected',
            stock_status = 'cancelled',
            settlement_status = 'cancelled',
            rejected_by = $2,
            rejected_at = now(),
            rejection_reason = $3
      WHERE id = $1`,
    [data.salesReturnId, data.rejectedBy, data.rejectionReason]
  );
};

exports.insertAuditLog = async (client, entry) => {
  await client.query(
    `INSERT INTO audit_logs (
       user_id, business_account_id, action, entity_type, entity_id, old_data, new_data, ip_address
     ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8)`,
    [
      entry.userId,
      entry.branchId,
      entry.action,
      entry.entityType,
      entry.entityId,
      entry.oldData ? JSON.stringify(entry.oldData) : null,
      JSON.stringify(entry.newData),
      entry.ipAddress || null,
    ]
  );
};

exports.findSalesReturnByClientRequestId = async (client, clientRequestId) => {
  const { rows } = await client.query(
    `SELECT id FROM sales_returns WHERE client_request_id = $1`,
    [clientRequestId]
  );
  if (rows.length === 0) return null;
  return exports.findSalesReturnById(client, Number(rows[0].id));
};

exports.lockSalesReturnForApproval = async (client, returnId) => {
  const { rows } = await client.query(
    `SELECT * FROM sales_returns WHERE id = $1 FOR UPDATE`,
    [returnId]
  );
  return rows[0] || null;
};

exports.lockSalesReturnItems = async (client, salesReturnId) => {
  const { rows } = await client.query(
    `SELECT sri.*, p.name AS product_name
       FROM sales_return_items sri
       JOIN products p ON p.id = sri.product_id
      WHERE sri.sales_return_id = $1
      ORDER BY sri.id
      FOR UPDATE OF sri`,
    [salesReturnId]
  );
  return rows;
};

exports.updateSalesReturnItemApproval = async (client, item) => {
  await client.query(
    `UPDATE sales_return_items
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

exports.updateSalesReturnApproval = async (client, data) => {
  await client.query(
    `UPDATE sales_returns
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
      data.salesReturnId,
      data.approvedBy,
      data.notes,
      data.taxableValue,
      data.gstAmount,
      data.totalAmount,
    ]
  );
};

exports.listEligibleSalesInvoices = async (
  queryable,
  {
    accountIds,
    businessAccountIds = null,
    userId,
    isOwner,
    search,
    customerId,
    dateFrom = null,
    dateTo = null,
    status = null,
    limit,
    offset,
  }
) => {
  if (status && status.toLowerCase() !== 'issued') {
    return { totalCount: 0, invoices: [], itemsByInvoiceId: new Map() };
  }

  const hasAccountFilter =
    Array.isArray(businessAccountIds) && businessAccountIds.length > 0;
  const params = [
    accountIds,
    Boolean(isOwner),
    userId,
    search,
    customerId,
    dateFrom,
    dateTo,
    hasAccountFilter ? businessAccountIds : null,
  ];

  const whereClause = `
    WHERE i.status = 'issued'
      AND i.business_account_id = ANY($1)
      AND ($8::bigint[] IS NULL OR i.business_account_id = ANY($8))
      AND ($2::boolean = TRUE OR EXISTS (
        SELECT 1 FROM user_business_accounts uba
         WHERE uba.user_id = $3 AND uba.business_account_id = i.business_account_id
      ))
      AND ($4::text IS NULL OR i.invoice_no ILIKE '%' || $4 || '%' OR pt.name ILIKE '%' || $4 || '%' OR pt.phone ILIKE '%' || $4 || '%')
      AND ($5::bigint IS NULL OR i.party_id = $5)
      AND ($6::date IS NULL OR i.invoice_date >= $6::date)
      AND ($7::date IS NULL OR i.invoice_date <= $7::date)
      AND EXISTS (
        SELECT 1
          FROM invoice_items ii
          LEFT JOIN (
            SELECT sri.invoice_item_id,
                   COALESCE(
                     SUM(
                       CASE
                         WHEN sr.status = 'pending' THEN sri.requested_quantity
                         ELSE sri.approved_quantity
                       END
                     ) FILTER (WHERE sr.status IN ('pending', 'approved', 'completed')),
                     0
                   ) AS reserved_qty
              FROM sales_return_items sri
              JOIN sales_returns sr ON sr.id = sri.sales_return_id
             GROUP BY sri.invoice_item_id
          ) res ON res.invoice_item_id = ii.id
         WHERE ii.invoice_id = i.id
           AND ii.product_id IS NOT NULL
           AND (ii.quantity - COALESCE(res.reserved_qty, 0)) > 0
      )
  `;

  const [countRes, headerRes] = await Promise.all([
    queryable.query(
      `SELECT COUNT(*)::int AS total_count
         FROM invoices i
         JOIN parties pt ON pt.id = i.party_id
         ${whereClause}`,
      params
    ),
    queryable.query(
      `SELECT i.id,
              i.invoice_no,
              i.business_account_id,
              b.display_name AS branch_name,
              i.invoice_date,
              i.status,
              i.grand_total,
              (COALESCE(i.advance_adjusted, 0) + COALESCE((
                SELECT SUM(pa.amount)
                  FROM payment_allocations pa
                  JOIN payments pm ON pm.id = pa.payment_id
                 WHERE pa.invoice_id = i.id
                   AND pm.status = 'success'
                   AND pm.deleted_at IS NULL
              ), 0))::numeric(14,2) AS paid_amount,
              i.party_id,
              pt.name AS party_name,
              pt.phone AS party_phone,
              pt.email AS party_email,
              pt.address_line AS party_address,
              pt.gstin AS party_gstin
         FROM invoices i
         JOIN business_accounts b ON b.id = i.business_account_id
         JOIN parties pt ON pt.id = i.party_id
         ${whereClause}
        ORDER BY i.invoice_date DESC, i.id DESC
        LIMIT $9 OFFSET $10`,
      [...params, limit, offset]
    ),
  ]);

  const totalCount = countRes.rows[0] ? Number(countRes.rows[0].total_count) : 0;
  if (headerRes.rows.length === 0) {
    return { totalCount, invoices: [], itemsByInvoiceId: new Map() };
  }

  const invoiceIds = headerRes.rows.map((r) => Number(r.id));
  const itemsRes = await queryable.query(
    `SELECT ii.id,
            ii.invoice_id,
            ii.product_id,
            p.code AS product_code,
            COALESCE(p.name, ii.description) AS product_name,
            COALESCE(ii.unit, p.unit) AS unit,
            ii.quantity AS original_quantity,
            ii.rate,
            ii.gst_rate,
            ii.line_total,
            COALESCE(res.reserved_qty, 0) AS reserved_qty
       FROM invoice_items ii
       JOIN products p ON p.id = ii.product_id
       LEFT JOIN (
         SELECT sri.invoice_item_id,
                COALESCE(
                  SUM(
                    CASE
                      WHEN sr.status = 'pending' THEN sri.requested_quantity
                      ELSE sri.approved_quantity
                    END
                  ) FILTER (WHERE sr.status IN ('pending', 'approved', 'completed')),
                  0
                ) AS reserved_qty
           FROM sales_return_items sri
           JOIN sales_returns sr ON sr.id = sri.sales_return_id
          GROUP BY sri.invoice_item_id
       ) res ON res.invoice_item_id = ii.id
      WHERE ii.invoice_id = ANY($1)
        AND ii.product_id IS NOT NULL
      ORDER BY ii.invoice_id ASC, ii.line_no ASC, ii.id ASC`,
    [invoiceIds]
  );

  const itemsByInvoiceId = new Map();
  for (const row of itemsRes.rows) {
    const key = Number(row.invoice_id);
    if (!itemsByInvoiceId.has(key)) itemsByInvoiceId.set(key, []);
    itemsByInvoiceId.get(key).push(row);
  }

  return {
    totalCount,
    invoices: headerRes.rows,
    itemsByInvoiceId,
  };
};

exports.findSalesReturnDetailById = async (
  queryable,
  { returnId, accountIds, userId, isOwner }
) => {
  const { rows: headerRows } = await queryable.query(
    `SELECT sr.id,
            sr.business_account_id,
            sr.invoice_id,
            sr.party_id,
            sr.return_no,
            sr.fiscal_year,
            sr.return_date,
            sr.reason,
            sr.notes,
            sr.preferred_settlement_method,
            sr.taxable_value,
            sr.gst_amount,
            sr.total_amount,
            sr.status,
            sr.approval_status,
            sr.stock_status,
            sr.settlement_status,
            sr.client_request_id,
            sr.rejection_reason,
            sr.cancel_reason,
            sr.receipt_reference,
            sr.created_at,
            sr.updated_at,
            sr.approved_at,
            sr.rejected_at,
            sr.cancelled_at,
            sr.received_at,
            sr.completed_at,
            i.invoice_no,
            b.display_name AS branch_name,
            pt.name AS party_name,
            pt.phone AS party_phone,
            u.full_name AS created_by_name,
            ua.full_name AS approved_by_name,
            ur.full_name AS rejected_by_name,
            uc.full_name AS cancelled_by_name,
            urcv.full_name AS received_by_name
       FROM sales_returns sr
       JOIN invoices i ON i.id = sr.invoice_id
       JOIN business_accounts b ON b.id = sr.business_account_id
       JOIN parties pt ON pt.id = sr.party_id
       LEFT JOIN users u ON u.id = sr.created_by
       LEFT JOIN users ua ON ua.id = sr.approved_by
       LEFT JOIN users ur ON ur.id = sr.rejected_by
       LEFT JOIN users uc ON uc.id = sr.cancelled_by
       LEFT JOIN users urcv ON urcv.id = sr.received_by
      WHERE sr.id = $1
        AND sr.business_account_id = ANY($2)
        AND ($3::boolean = TRUE OR EXISTS (
          SELECT 1 FROM user_business_accounts uba
           WHERE uba.user_id = $4 AND uba.business_account_id = sr.business_account_id
        ))`,
    [returnId, accountIds, Boolean(isOwner), userId]
  );
  if (headerRows.length === 0) return null;

  const [itemRes, historyRes, settlementRes] = await Promise.all([
    queryable.query(
      `SELECT sri.id,
              sri.invoice_item_id,
              sri.product_id,
              sri.quantity,
              sri.requested_quantity,
              sri.approved_quantity,
              sri.resalable_quantity,
              sri.damaged_quantity,
              sri.is_condition_inspected,
              sri.inspection_notes,
              sri.rate,
              sri.gst_rate,
              sri.line_total,
              p.code AS product_code,
              p.name AS product_name,
              COALESCE(ii.unit, p.unit) AS unit,
              ii.quantity AS invoice_item_quantity,
              ii.line_total AS invoice_item_line_total
         FROM sales_return_items sri
         JOIN products p ON p.id = sri.product_id
         LEFT JOIN invoice_items ii ON ii.id = sri.invoice_item_id
        WHERE sri.sales_return_id = $1
        ORDER BY sri.id ASC`,
      [returnId]
    ),
    queryable.query(
      `SELECT id, event_type, actor_name, note, occurred_at
         FROM return_history
        WHERE return_type = 'sales' AND sales_return_id = $1
        ORDER BY occurred_at ASC, id ASC`,
      [returnId]
    ),
    queryable.query(
      `SELECT rs.id,
              rs.return_type,
              rs.sales_return_id,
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
        WHERE rs.return_type = 'sales' AND rs.sales_return_id = $1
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

exports.findSalesReturnById = async (client, returnId) => {
  const { rows: headerRows } = await client.query(
    `SELECT sr.*,
            i.invoice_no,
            b.display_name AS branch_name,
            pt.name AS party_name,
            pt.phone AS party_phone,
            u.full_name AS created_by_name,
            ua.full_name AS approved_by_name,
            ur.full_name AS rejected_by_name,
            uc.full_name AS cancelled_by_name,
            urcv.full_name AS received_by_name
       FROM sales_returns sr
       JOIN invoices i ON i.id = sr.invoice_id
       JOIN business_accounts b ON b.id = sr.business_account_id
       JOIN parties pt ON pt.id = sr.party_id
       LEFT JOIN users u ON u.id = sr.created_by
       LEFT JOIN users ua ON ua.id = sr.approved_by
       LEFT JOIN users ur ON ur.id = sr.rejected_by
       LEFT JOIN users uc ON uc.id = sr.cancelled_by
       LEFT JOIN users urcv ON urcv.id = sr.received_by
      WHERE sr.id = $1`,
    [returnId]
  );
  if (headerRows.length === 0) return null;

  const { rows: itemRows } = await client.query(
    `SELECT sri.*,
            p.code AS product_code,
            p.name AS product_name,
            COALESCE(ii.unit, p.unit) AS unit,
            ii.quantity AS invoice_item_quantity,
            ii.line_total AS invoice_item_line_total
       FROM sales_return_items sri
       JOIN products p ON p.id = sri.product_id
       LEFT JOIN invoice_items ii ON ii.id = sri.invoice_item_id
      WHERE sri.sales_return_id = $1
      ORDER BY sri.id`,
    [returnId]
  );

  const { rows: historyRows } = await client.query(
    `SELECT id, event_type, actor_name, note, occurred_at
       FROM return_history
      WHERE return_type = 'sales' AND sales_return_id = $1
      ORDER BY id`,
    [returnId]
  );

  const { rows: settlementRows } = await client.query(
    `SELECT rs.*, u.full_name AS recorded_by_name
       FROM return_settlements rs
       LEFT JOIN users u ON u.id = rs.recorded_by
      WHERE rs.return_type = 'sales' AND rs.sales_return_id = $1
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

exports.findSalesReturnItemsByReturnIds = async (queryable, returnIds) => {
  if (!Array.isArray(returnIds) || returnIds.length === 0) {
    return new Map();
  }
  const { rows } = await queryable.query(
    `SELECT sri.id,
            sri.sales_return_id,
            sri.invoice_item_id,
            sri.product_id,
            sri.quantity,
            sri.requested_quantity,
            sri.approved_quantity,
            sri.resalable_quantity,
            sri.damaged_quantity,
            sri.is_condition_inspected,
            sri.inspection_notes,
            sri.rate,
            sri.gst_rate,
            sri.line_total,
            p.code AS product_code,
            p.name AS product_name,
            COALESCE(ii.unit, p.unit) AS unit,
            ii.quantity AS invoice_item_quantity,
            ii.line_total AS invoice_item_line_total
       FROM sales_return_items sri
       JOIN products p ON p.id = sri.product_id
       LEFT JOIN invoice_items ii ON ii.id = sri.invoice_item_id
      WHERE sri.sales_return_id = ANY($1)
      ORDER BY sri.sales_return_id ASC, sri.id ASC`,
    [returnIds]
  );

  const map = new Map();
  for (const row of rows) {
    const key = Number(row.sales_return_id);
    if (!map.has(key)) map.set(key, []);
    map.get(key).push(row);
  }
  return map;
};

exports.findSalesReturnStockAdjustments = async (
  queryable,
  { returnId, accountIds, userId, isOwner }
) => {
  const { rows: srRows } = await queryable.query(
    `SELECT sr.id, sr.received_at, sr.receipt_reference
       FROM sales_returns sr
      WHERE sr.id = $1
        AND sr.business_account_id = ANY($2)
        AND ($3::boolean = TRUE OR EXISTS (
          SELECT 1 FROM user_business_accounts uba
           WHERE uba.user_id = $4 AND uba.business_account_id = sr.business_account_id
        ))`,
    [returnId, accountIds, Boolean(isOwner), userId]
  );
  if (srRows.length === 0) return null;

  const { rows } = await queryable.query(
    `WITH sm AS (
       SELECT id, business_account_id, product_id, movement_type, quantity,
              'resalable'::text AS condition, ref_type, ref_id, sales_return_item_id,
              notes, created_by, created_at
         FROM stock_movements
        WHERE ref_type = 'sales_return' AND ref_id = $1
       UNION ALL
       SELECT id + 1000000000, business_account_id, product_id, movement_type, quantity,
              'damaged'::text, ref_type, ref_id, NULL::bigint,
              notes, created_by, created_at
         FROM damaged_stock_movements
        WHERE ref_type = 'sales_return' AND ref_id = $1
     )
     SELECT sm.id,
            sm.business_account_id,
            sm.product_id,
            sm.movement_type,
            sm.quantity,
            sm.condition,
            sm.ref_id,
            sm.sales_return_item_id,
            sm.notes,
            sm.created_at,
            p.name AS product_name,
            u.full_name AS created_by_name,
            sr.received_at,
            sr.receipt_reference
       FROM sm
       JOIN sales_returns sr ON sr.id = sm.ref_id
       JOIN products p ON p.id = sm.product_id
       LEFT JOIN users u ON u.id = sm.created_by
      WHERE sm.ref_type = 'sales_return'
        AND sm.ref_id = $1
      ORDER BY sm.id ASC`,
    [returnId]
  );

  return rows;
};
