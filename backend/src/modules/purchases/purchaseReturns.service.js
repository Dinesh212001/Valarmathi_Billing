// ============================================================
// PURCHASE RETURNS
// PENDING -> APPROVED -> RETURNED
// Stock and returned_quantity change ONLY when status becomes RETURNED.
// ============================================================

const {
  pool,
  AppError,
  withTx,
  DATE_RE,
  num,
  r2,
  fiscalYear,
  parseId,
} = require("./purchases.helpers");

const { lockPurchase } = require("./purchases.service");

// ------------------------------------------------------------
// RETURN SELECT
// ------------------------------------------------------------

const RETURN_SELECT = `
  SELECT
      pr.id,
      pr.return_no,
      to_char(pr.return_date, 'YYYY-MM-DD') AS return_date,
      pr.reason,
      pr.notes,
      pr.status,
      pr.total_amount,
      pr.purchase_id,
      p.purchase_no,
      p.supplier_invoice_no,
      s.name AS supplier_name,
      s.phone AS supplier_phone,
      ba.display_name AS business_account
  FROM purchase_returns pr
  JOIN purchases p
      ON p.id = pr.purchase_id
  JOIN suppliers s
      ON s.id = pr.supplier_id
  JOIN business_accounts ba
      ON ba.id = pr.business_account_id
`;

// ------------------------------------------------------------
// RETURN ITEMS QUERY
// ------------------------------------------------------------

const RETURN_ITEMS_SQL = `
  SELECT
      ri.purchase_return_id,
      ri.quantity,
      ri.rate,
      ri.gst_rate,
      ri.discount_amount AS return_discount,
      ri.taxable_value,
      ri.gst_amount,
      ri.line_total,
      pi.item_code,
      pi.product_name,
      pi.quantity AS purchased_quantity,
      pi.returned_quantity,
      pi.discount_amount AS item_discount,
      prd.code AS product_code
  FROM purchase_return_items ri
  JOIN purchase_items pi
      ON pi.id = ri.purchase_item_id
  JOIN products prd
      ON prd.id = ri.product_id
  WHERE ri.purchase_return_id = ANY($1::bigint[])
  ORDER BY ri.id
`;

// ------------------------------------------------------------
// HYDRATE RETURN DETAILS
// ------------------------------------------------------------

async function hydrateReturns(client, rows) {
  if (!rows.length) return [];

  const { rows: items } = await client.query(RETURN_ITEMS_SQL, [
    rows.map((r) => r.id),
  ]);

  const byReturn = new Map();

  for (const item of items) {
    const key = String(item.purchase_return_id);

    if (!byReturn.has(key)) {
      byReturn.set(key, []);
    }

    byReturn.get(key).push({
      product: item.product_name || "",
      productId: item.product_code || "",
      purchaseItemId: item.item_code || "",
      purchasedQuantity: Number(item.purchased_quantity),
      previouslyReturnedQuantity: Number(item.returned_quantity),
      returnQuantity: Number(item.quantity),
      rate: Number(item.rate),
      discountAmount: Number(item.item_discount),
      gstRate: Number(item.gst_rate),
      taxableAmount: Number(item.taxable_value),
      gstAmount: Number(item.gst_amount),
      totalAmount: Number(item.line_total),
    });
  }

  return rows.map((r) => {
    const returnItems = byReturn.get(String(r.id)) || [];

    return {
      id: Number(r.id),
      returnId: r.return_no,
      purchaseDbId: Number(r.purchase_id),
      purchaseId: r.purchase_no,
      supplier: r.supplier_name,
      supplierPhone: r.supplier_phone || "",
      invoiceNumber: r.supplier_invoice_no || "",
      businessAccount: r.business_account,
      returnDate: r.return_date,
      reason: r.reason || "",
      notes: r.notes || "",
      status: String(r.status).toUpperCase(),
      totalAmount: Number(r.total_amount),
      totalQuantity: returnItems.reduce(
        (sum, item) => sum + item.returnQuantity,
        0,
      ),
      items: returnItems,
    };
  });
}

// ------------------------------------------------------------
// LIST RETURNS
// ------------------------------------------------------------

async function listReturns(options = {}) {
  const allowedIds = options.businessAccountIds || [];

  if (!Array.isArray(allowedIds) || allowedIds.length === 0) {
    return [];
  }

  const params = [allowedIds];
  const where = ["pr.business_account_id = ANY($1::bigint[])"];

  if (options.status && options.status !== "All") {
    params.push(String(options.status).toLowerCase());
    where.push(`pr.status = $${params.length}`);
  }

  if (options.purchaseId) {
    params.push(parseId(options.purchaseId, "purchase ID"));
    where.push(`pr.purchase_id = $${params.length}`);
  }

  const { rows } = await pool.query(
    `${RETURN_SELECT}
     WHERE ${where.join(" AND ")}
     ORDER BY pr.id DESC`,
    params,
  );

  return hydrateReturns(pool, rows);
}

// ------------------------------------------------------------
// GET ONE RETURN
// Internal use inside this service.
// ------------------------------------------------------------

async function getReturn(client, returnId) {
  const { rows } = await client.query(
    `${RETURN_SELECT}
     WHERE pr.id = $1`,
    [returnId],
  );

  if (!rows.length) {
    throw new AppError("Return not found", 404);
  }

  return (await hydrateReturns(client, rows))[0];
}

// ------------------------------------------------------------
// CREATE RETURN
// ------------------------------------------------------------

async function createReturn(data, userId, businessAccountIds = []) {
  const purchaseId = parseId(data.purchaseDbId, "purchase ID");

  if (!Array.isArray(businessAccountIds) || businessAccountIds.length === 0) {
    throw new AppError("Business account access is required", 403);
  }

  if (!DATE_RE.test(data.returnDate || "")) {
    throw new AppError("Return date must be in YYYY-MM-DD format");
  }

  if (!String(data.reason || "").trim()) {
    throw new AppError("Return reason is required");
  }

  if (!Array.isArray(data.items) || data.items.length === 0) {
    throw new AppError("Add at least one product to return");
  }

  return withTx(async (client) => {
    // Lock purchase and validate business account access.
    const purchase = await lockPurchase(client, purchaseId, businessAccountIds);

    if (purchase.status !== "received") {
      throw new AppError("Only RECEIVED purchases can be returned", 409);
    }

    const {
      rows: [purchaseDate],
    } = await client.query(`SELECT to_char($1::date, 'YYYY-MM-DD') AS date`, [
      purchase.purchase_date,
    ]);

    if (data.returnDate < purchaseDate.date) {
      throw new AppError("Return date cannot be before the purchase date");
    }

    // Load purchase items and quantities already reserved
    // by other PENDING or APPROVED returns.
    const { rows: purchaseItems } = await client.query(
      `SELECT
          pi.id,
          pi.item_code,
          pi.product_id,
          pi.product_name,
          pi.quantity,
          pi.returned_quantity,
          pi.rate,
          pi.discount_amount,
          pi.gst_rate,
          COALESCE(
            (
              SELECT SUM(ri.quantity)
              FROM purchase_return_items ri
              JOIN purchase_returns r
                ON r.id = ri.purchase_return_id
              WHERE ri.purchase_item_id = pi.id
                AND r.status IN ('pending', 'approved')
            ),
            0
          ) AS reserved
       FROM purchase_items pi
       WHERE pi.purchase_id = $1
       ORDER BY pi.line_no
       FOR UPDATE OF pi`,
      [purchaseId],
    );

    const itemsByCode = new Map(
      purchaseItems.map((item) => [item.item_code, item]),
    );

    const usedItems = new Set();
    const lines = [];

    for (const requestedItem of data.items) {
      const purchaseItem = itemsByCode.get(
        String(requestedItem.purchaseItemId),
      );

      if (!purchaseItem) {
        throw new AppError(
          `Unknown purchase item: ${requestedItem.purchaseItemId}`,
        );
      }

      if (usedItems.has(String(purchaseItem.id))) {
        throw new AppError(`${purchaseItem.product_name} is added twice`);
      }

      usedItems.add(String(purchaseItem.id));

      const quantity = num(requestedItem.returnQuantity);

      const available =
        Number(purchaseItem.quantity) -
        Number(purchaseItem.returned_quantity) -
        Number(purchaseItem.reserved);

      if (!(quantity > 0)) {
        throw new AppError(
          `${purchaseItem.product_name}: enter a return quantity`,
        );
      }

      if (quantity > available + 0.0001) {
        throw new AppError(
          `${purchaseItem.product_name}: only ${available} available to return`,
          409,
        );
      }

      const subtotal = r2(quantity * Number(purchaseItem.rate));

      const discount = r2(
        (Number(purchaseItem.discount_amount) / Number(purchaseItem.quantity)) *
          quantity,
      );

      const taxable = r2(Math.max(subtotal - discount, 0));

      const gst = r2((taxable * Number(purchaseItem.gst_rate)) / 100);

      lines.push({
        purchaseItem,
        quantity,
        discount,
        taxable,
        gst,
        total: r2(taxable + gst),
      });
    }

    // Generate return number using document sequence.
    const fy = fiscalYear(data.returnDate);
    const {
      rows: [sequence],
    } = await client.query(
      `SELECT *
       FROM next_document_number(
         $1,
         'purchase_return',
         $2
       )`,
      [purchase.business_account_id, fy],
    );

    const taxable = r2(lines.reduce((sum, line) => sum + line.taxable, 0));

    const gst = r2(lines.reduce((sum, line) => sum + line.gst, 0));

    const total = r2(lines.reduce((sum, line) => sum + line.total, 0));

    const {
      rows: [savedReturn],
    } = await client.query(
      `INSERT INTO purchase_returns
         (
           business_account_id,
           sequence_id,
           seq_no,
           return_no,
           fiscal_year,
           purchase_id,
           supplier_id,
           return_date,
           reason,
           notes,
           taxable_value,
           gst_amount,
           total_amount,
           status,
           created_by,
           updated_at
         )
       VALUES
         ($1,$2,$3,$4,$5,$6,$7,$8,$9,
          NULLIF($10::text,''),$11,$12,$13,
          'pending',$14,NOW())
       RETURNING id`,
      [
        purchase.business_account_id,
        sequence.out_sequence_id,
        sequence.out_seq_no,
        sequence.out_doc_no,
        fy,
        purchaseId,
        purchase.supplier_id,
        data.returnDate,
        String(data.reason).trim(),
        String(data.notes || "").trim(),
        taxable,
        gst,
        total,
        userId,
      ],
    );

    // Insert each returned product.
    for (const line of lines) {
      await client.query(
        `INSERT INTO purchase_return_items
           (
             purchase_return_id,
             product_id,
             quantity,
             requested_quantity,
             rate,
             gst_rate,
             line_total,
             purchase_item_id,
             discount_amount,
             taxable_value,
             gst_amount
           )
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11)`,
        [
          savedReturn.id,
          line.purchaseItem.product_id,
          line.quantity,
          line.quantity,
          Number(line.purchaseItem.rate),
          Number(line.purchaseItem.gst_rate),
          line.total,
          line.purchaseItem.id,
          line.discount,
          line.taxable,
          line.gst,
        ],
      );
    }

    return getReturn(client, savedReturn.id);
  });
}

// ------------------------------------------------------------
// CHANGE RETURN STATUS
// PENDING -> APPROVED -> RETURNED
// ------------------------------------------------------------

async function changeReturnStatus(
  returnIdParam,
  statusUpper,
  userId,
  businessAccountIds = [],
) {
  const returnId = parseId(returnIdParam, "return ID");

  if (!Array.isArray(businessAccountIds) || businessAccountIds.length === 0) {
    throw new AppError("Business account access is required", 403);
  }

  const rawStatus = String(statusUpper || "").toLowerCase();
  const nextStatus = rawStatus === "returned" ? "completed" : rawStatus;

  const allowedTransitions = {
    pending: "approved",
    approved: "completed",
  };

  return withTx(async (client) => {
    // Lock return and its purchase and verify account access.
    const {
      rows: [returnRecord],
    } = await client.query(
      `SELECT pr.*
       FROM purchase_returns pr
       JOIN purchases p
         ON p.id = pr.purchase_id
       WHERE pr.id = $1
         AND pr.business_account_id = ANY($2::bigint[])
         AND p.deleted_at IS NULL
       FOR UPDATE OF pr, p`,
      [returnId, businessAccountIds],
    );

    if (!returnRecord) {
      throw new AppError("Return not found or access denied", 404);
    }

    if (returnRecord.status === "completed") {
      throw new AppError("This return is already completed", 409);
    }

    if (allowedTransitions[returnRecord.status] !== nextStatus) {
      throw new AppError(
        `Invalid status change (${returnRecord.status.toUpperCase()} -> ${nextStatus.toUpperCase()})`,
        409,
      );
    }

    // APPROVED: stock and returned quantity remain unchanged.
    if (nextStatus === "approved") {
      await client.query(
        `UPDATE purchase_returns
         SET status = 'approved',
               approved_by = $2,
             approved_at = NOW(),
             updated_at = NOW()
         WHERE id = $1`,
        [returnId, userId],
      );

      return getReturn(client, returnId);
    }

    // RETURNED: stock and returned quantity change here only.
    const purchase = await lockPurchase(
      client,
      returnRecord.purchase_id,
      businessAccountIds,
    );

    if (purchase.status !== "received") {
      throw new AppError("Only RECEIVED purchases can be returned", 409);
    }

    const { rows: lines } = await client.query(
      `SELECT
          ri.quantity AS return_quantity,
          pi.id AS item_id,
          pi.product_id,
          pi.product_name,
          pi.quantity,
          pi.returned_quantity
       FROM purchase_return_items ri
       JOIN purchase_items pi
         ON pi.id = ri.purchase_item_id
       WHERE ri.purchase_return_id = $1
       ORDER BY ri.id
       FOR UPDATE OF pi`,
      [returnId],
    );

    if (!lines.length) {
      throw new AppError("This return has no products", 409);
    }

    // Validate all lines before modifying stock.
    for (const line of lines) {
      if (
        Number(line.returned_quantity) + Number(line.return_quantity) >
        Number(line.quantity) + 0.0001
      ) {
        throw new AppError(
          `${line.product_name}: return quantity is more than the purchased quantity`,
          409,
        );
      }
    }

    // Update returned quantity and create stock movement.
    for (const line of lines) {
      await client.query(
        `UPDATE purchase_items
         SET returned_quantity = returned_quantity + $2
         WHERE id = $1`,
        [line.item_id, line.return_quantity],
      );

      await client.query(
        `INSERT INTO stock_movements
           (
             business_account_id,
             product_id,
             movement_type,
             quantity,
             ref_type,
             ref_id,
             notes,
             created_by
           )
         VALUES
           ($1,$2,'purchase_return_out',$3,
            'purchase_return',$4,$5,$6)`,
        [
          returnRecord.business_account_id,
          line.product_id,
          -Number(line.return_quantity),
          returnId,
          `Purchase return ${returnRecord.return_no}`,
          userId,
        ],
      );
    }

    await client.query(
      `UPDATE purchase_returns
       SET status = 'completed',
           stock_movement_status = 'completed',
           settlement_status = 'completed',
           completed_at = NOW(),
           returned_by = $2,
           returned_at = NOW(),
           updated_at = NOW()
       WHERE id = $1`,
      [returnId, userId],
    );

    return getReturn(client, returnId);
  });
}

// ------------------------------------------------------------
// EXPORTS
// ------------------------------------------------------------

module.exports = {
  listReturns,
  createReturn,
  changeReturnStatus,
};
