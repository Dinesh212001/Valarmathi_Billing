const db = require("../../config/db");
const ApiError = require("../../utils/ApiError");
const crypto = require("crypto");

// --------------------------------------------------
// HELPERS
// --------------------------------------------------

function number(value, field, allowZero = true) {
  const n = Number(value ?? 0);

  if (!Number.isFinite(n) || (allowZero ? n < 0 : n <= 0)) {
    throw new ApiError(400, `Invalid ${field}`);
  }

  return n;
}

function fiscalYear(date) {
  const [year, month] = String(date).split("-").map(Number);
  const start = month >= 4 ? year : year - 1;
  return `${start}-${String(start + 1).slice(-2)}`;
}

function normalizeStatus(status) {
  const value = String(status || "DRAFT").toUpperCase();

  if (!["DRAFT", "RECEIVED", "CANCELLED"].includes(value)) {
    throw new ApiError(400, "Invalid purchase status");
  }

  return value.toLowerCase();
}

function normalizeDate(value) {
  const raw = String(value || "").trim();

  // Keep date-only values unchanged (YYYY-MM-DD).
  if (/^\d{4}-\d{2}-\d{2}$/.test(raw)) {
    const [year, month, day] = raw.split("-").map(Number);
    const check = new Date(Date.UTC(year, month - 1, day));

    if (
      check.getUTCFullYear() !== year ||
      check.getUTCMonth() !== month - 1 ||
      check.getUTCDate() !== day
    ) {
      throw new ApiError(400, "Invalid purchase date");
    }

    return raw;
  }

  const date = raw ? new Date(raw) : new Date();

  if (Number.isNaN(date.getTime())) {
    throw new ApiError(400, "Invalid purchase date");
  }

  const year = date.getFullYear();
  const month = String(date.getMonth() + 1).padStart(2, "0");
  const day = String(date.getDate()).padStart(2, "0");

  return `${year}-${month}-${day}`;
}

// --------------------------------------------------
// CREATE OR FIND SUPPLIER
// --------------------------------------------------

async function findOrCreateSupplier(client, data) {
  const name = String(data.supplier || "").trim();

  if (!name) {
    throw new ApiError(400, "Supplier name is required");
  }

  const existing = await client.query(
    `SELECT id, supplier_code, name
       FROM suppliers
      WHERE lower(trim(name)) = lower(trim($1))
      LIMIT 1
      FOR UPDATE`,
    [name],
  );

  if (existing.rows.length) {
    const supplier = existing.rows[0];

    await client.query(
      `UPDATE suppliers
          SET phone = COALESCE(NULLIF($1, ''), phone),
              address_line = COALESCE(NULLIF($2, ''), address_line),
              is_active = TRUE
        WHERE id = $3`,
      [
        String(data.supplierPhone || "").trim(),
        String(data.supplierAddress || "").trim(),
        supplier.id,
      ],
    );

    return supplier;
  }

  const result = await client.query(
    `INSERT INTO suppliers
       (name, phone, address_line, is_active)
     VALUES ($1, $2, $3, TRUE)
     RETURNING id, supplier_code, name`,
    [
      name,
      String(data.supplierPhone || "").trim() || null,
      String(data.supplierAddress || "").trim() || null,
    ],
  );

  return result.rows[0];
}

// --------------------------------------------------
// CREATE OR FIND PRODUCT
// --------------------------------------------------

async function findOrCreateProduct(client, item) {
  const name = String(item.product || "").trim();

  if (!name) {
    throw new ApiError(400, "Product name is required");
  }

  const existing = await client.query(
    `SELECT id, code, name, hsn_code, gst_rate
       FROM products
      WHERE lower(trim(name)) = lower(trim($1))
        AND is_active = TRUE
      LIMIT 1
      FOR UPDATE`,
    [name],
  );

  if (existing.rows.length) {
    return existing.rows[0];
  }

  const gstRate = number(item.gstRate, "GST rate");

  if (gstRate > 28) {
    throw new ApiError(400, "GST rate cannot exceed 28%");
  }

  const code = `PUR-${crypto.randomUUID()}`;

  const result = await client.query(
    `INSERT INTO products
       (
         code,
         name,
         hsn_code,
         gst_rate,
         dimensions,
         unit,
         selling_price,
         production_cost,
         is_active
       )
     VALUES ($1, $2, '', $3, $4, 'Pc(s)', 0, 0, TRUE)
     RETURNING id, code, name, hsn_code, gst_rate`,
    [
      code,
      name,
      gstRate,
      `${number(item.widthFeet, "width")} x ${number(item.heightFeet, "height")} ft`,
    ],
  );

  return result.rows[0];
}

// --------------------------------------------------
// CREATE PURCHASE
// --------------------------------------------------

async function create(data, options = {}) {
  const client = await db.pool.connect();

  try {
    await client.query("BEGIN");

    const accountName = String(data.businessAccount || "").trim();

    if (!accountName) {
      throw new ApiError(400, "Business account is required");
    }

    if (!Array.isArray(data.items) || data.items.length === 0) {
      throw new ApiError(400, "At least one purchase item is required");
    }

    const accountResult = await client.query(
      `SELECT id, code, display_name, short_prefix, state_code
         FROM business_accounts
        WHERE (
          lower(trim(display_name)) = lower(trim($1))
          OR lower(trim(COALESCE(legal_name, ''))) = lower(trim($1))
          OR (code = 'SRI' AND lower(trim($1)) = 'sri valarmathi industries')
          OR (code = 'SFA' AND lower(trim($1)) IN ('sri valarmathi furnitures and appliances', 'sri valarmathi furniture and appliance'))
        )
          AND is_active = TRUE
        LIMIT 1
        FOR SHARE`,
      [accountName],
    );

    if (!accountResult.rows.length) {
      throw new ApiError(400, "Invalid business account");
    }

    const account = accountResult.rows[0];

    const allowedIds = options.businessAccountIds;

    if (
      Array.isArray(allowedIds) &&
      !allowedIds.map(String).includes(String(account.id))
    ) {
      throw new ApiError(
        403,
        "You do not have access to this business account",
      );
    }

    const purchaseDate = normalizeDate(data.purchaseDate);
    const fy = fiscalYear(purchaseDate);

    const supplier = await findOrCreateSupplier(client, data);

    const prefix = account.short_prefix || "VI";

    // --------------------------------------------------
    // VALIDATE ITEMS AND CALCULATE TOTALS
    // --------------------------------------------------

    let subtotal = 0;
    let discountTotal = 0;
    let taxableTotal = 0;
    let gstTotal = 0;
    let grandTotal = 0;

    const preparedItems = [];

    for (let index = 0; index < data.items.length; index++) {
      const item = data.items[index];

      const quantity = number(item.quantity, "quantity", false);
      const rate = number(item.rate, "rate", false);
      const discount = number(item.discountAmount, "discount");
      const gstRate = number(item.gstRate, "GST rate");

      const width = number(item.widthFeet, "width", false);
      const height = number(item.heightFeet, "height", false);

      if (gstRate > 28) {
        throw new ApiError(400, "GST rate cannot exceed 28%");
      }

      if (discount > quantity * rate) {
        throw new ApiError(400, "Discount cannot exceed subtotal");
      }

      if (width > 100 || height > 100) {
        throw new ApiError(400, "Invalid product dimensions");
      }

      const product = await findOrCreateProduct(client, item);

      const lineSubtotal = quantity * rate;
      const taxable = lineSubtotal - discount;
      const gst = (taxable * gstRate) / 100;
      const lineTotal = taxable + gst;

      subtotal += lineSubtotal;
      discountTotal += discount;
      taxableTotal += taxable;
      gstTotal += gst;
      grandTotal += lineTotal;

      preparedItems.push({
        productId: product.id,
        productName: product.name,
        hsnCode: product.hsn_code || "",
        quantity,
        rate,
        discount,
        gstRate,
        taxable,
        gst,
        lineTotal,
        width,
        height,
        lineNo: index + 1,
      });
    }

    // --------------------------------------------------
    // PURCHASE NUMBER SEQUENCE
    // --------------------------------------------------

    const sequenceResult = await client.query(
      `SELECT *
         FROM next_document_number($1, 'purchase', $2)`,
      [account.id, fy],
    );

    if (!sequenceResult.rows.length) {
      throw new ApiError(500, "Unable to generate purchase number");
    }

    const sequence = sequenceResult.rows[0];

    const purchaseNo = sequence.out_doc_no;
    const sequenceId = sequence.out_sequence_id;
    const seqNo = sequence.out_seq_no;

    // --------------------------------------------------
    // GST SPLIT
    // UI currently collects GST rate but not supplier state.
    // Therefore use intra-state CGST / SGST split.
    // --------------------------------------------------

    const cgst = Math.round((gstTotal / 2) * 100) / 100;
    const sgst = Math.round((gstTotal - cgst) * 100) / 100;
    const igst = 0;

    // --------------------------------------------------
    // INSERT PURCHASE HEADER
    // --------------------------------------------------

    const purchaseResult = await client.query(
      `INSERT INTO purchases
       (
         business_account_id,
         sequence_id,
         seq_no,
         purchase_no,
         fiscal_year,
         supplier_id,
         supplier_invoice_no,
         purchase_date,
         subtotal,
         discount_total,
         taxable_value,
         cgst_amount,
         sgst_amount,
         igst_amount,
         grand_total,
         amount_paid,
         status,
         notes,
         created_by
       )
       VALUES
       ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,
        $12,$13,$14,$15,0,$16,$17,$18)
       RETURNING *`,
      [
        account.id,
        sequenceId,
        seqNo,
        purchaseNo,
        fy,
        supplier.id,
        String(data.invoiceNumber || "").trim() || null,
        purchaseDate,
        subtotal,
        discountTotal,
        taxableTotal,
        cgst,
        sgst,
        igst,
        grandTotal,
        normalizeStatus(data.purchaseStatus),
        String(data.notes || "").trim() || null,
        options.userId || null,
      ],
    );

    const purchase = purchaseResult.rows[0];

    // --------------------------------------------------
    // INSERT PURCHASE ITEMS
    // --------------------------------------------------

    const savedItems = [];

    for (const item of preparedItems) {
      const itemCode = `${prefix}-${purchaseNo}-ITEM-${String(item.lineNo).padStart(3, "0")}`;

      const result = await client.query(
        `INSERT INTO purchase_items
         (
           purchase_id,
           line_no,
           product_id,
           hsn_code,
           quantity,
           rate,
           gst_rate,
           taxable_value,
           gst_amount,
           line_total,
           item_code,
           product_name,
           discount_amount,
           returned_quantity,
           width_ft,
           height_ft
         )
         VALUES
         ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,0,$14,$15)
         RETURNING *`,
        [
          purchase.id,
          item.lineNo,
          item.productId,
          item.hsnCode,
          item.quantity,
          item.rate,
          item.gstRate,
          item.taxable,
          item.gst,
          item.lineTotal,
          itemCode,
          item.productName,
          item.discount,
          item.width,
          item.height,
        ],
      );

      savedItems.push(result.rows[0]);
    }

    await client.query("COMMIT");

    return {
      purchase,
      supplier,
      businessAccount: account,
      items: savedItems,
      totals: {
        subtotal,
        discountTotal,
        taxableAmount: taxableTotal,
        gstAmount: gstTotal,
        cgstAmount: cgst,
        sgstAmount: sgst,
        igstAmount: igst,
        grandTotal,
      },
    };
  } catch (error) {
    await client.query("ROLLBACK");
    throw error;
  } finally {
    client.release();
  }
}

// --------------------------------------------------
// UPDATE PURCHASE
// --------------------------------------------------

async function update(purchaseId, data, options = {}) {
  const id = Number(purchaseId);

  if (!Number.isInteger(id) || id <= 0) {
    throw new ApiError(400, "Invalid purchase ID");
  }

  if (!Array.isArray(data.items) || data.items.length === 0) {
    throw new ApiError(400, "At least one purchase item is required");
  }

  const allowedIds = options.businessAccountIds || [];
  const client = await db.pool.connect();

  try {
    await client.query("BEGIN");

    // Lock the existing purchase
    const purchaseResult = await client.query(
      `SELECT *
         FROM purchases
        WHERE id = $1
          AND business_account_id = ANY($2::bigint[])
        FOR UPDATE`,
      [id, allowedIds],
    );

    if (!purchaseResult.rows.length) {
      throw new ApiError(404, "Purchase not found or access denied");
    }

    const oldPurchase = purchaseResult.rows[0];

    // Business account
    const accountName = String(data.businessAccount || "").trim();

    const accountResult = await client.query(
      `SELECT id, code, display_name, short_prefix, state_code
         FROM business_accounts
        WHERE (
          lower(trim(display_name)) = lower(trim($1))
          OR lower(trim(COALESCE(legal_name, ''))) = lower(trim($1))
          OR (code = 'SRI' AND lower(trim($1)) = 'sri valarmathi industries')
          OR (code = 'SFA' AND lower(trim($1)) IN ('sri valarmathi furnitures and appliances', 'sri valarmathi furniture and appliance'))
        )
          AND is_active = TRUE
        LIMIT 1
        FOR SHARE`,
      [accountName],
    );

    if (!accountResult.rows.length) {
      throw new ApiError(400, "Invalid business account");
    }

    const account = accountResult.rows[0];

    // Do not move an existing purchase to another business account.
    if (String(account.id) !== String(oldPurchase.business_account_id)) {
      throw new ApiError(
        400,
        "Business account cannot be changed for an existing purchase",
      );
    }

    const supplier = await findOrCreateSupplier(client, data);

    // Supplier cannot be changed after payments or returns exist.
    if (String(supplier.id) !== String(oldPurchase.supplier_id)) {
      const history = await client.query(
        `SELECT
           EXISTS (
             SELECT 1 FROM purchase_payments
              WHERE purchase_id = $1
           )
           OR EXISTS (
             SELECT 1 FROM purchase_returns
              WHERE purchase_id = $1
           ) AS has_history`,
        [id],
      );

      if (history.rows[0].has_history) {
        throw new ApiError(
          400,
          "Supplier cannot be changed because payment or return history exists",
        );
      }
    }

    const purchaseDate = normalizeDate(data.purchaseDate);
    const status = normalizeStatus(data.purchaseStatus);

    const oldItemsResult = await client.query(
      `SELECT *
         FROM purchase_items
        WHERE purchase_id = $1
        FOR UPDATE`,
      [id],
    );

    const oldItems = new Map(
      oldItemsResult.rows.map((item) => [String(item.id), item]),
    );

    let nextLineNo =
      Math.max(0, ...oldItemsResult.rows.map((item) => Number(item.line_no))) +
      1;

    const retainedIds = new Set();
    const savedItems = [];

    let subtotal = 0;
    let discountTotal = 0;
    let taxableTotal = 0;
    let gstTotal = 0;
    let grandTotal = 0;

    const prefix = account.short_prefix || "VI";

    // Validate and save every submitted item.
    for (let index = 0; index < data.items.length; index++) {
      const item = data.items[index];

      const quantity = number(item.quantity, "quantity", false);
      const rate = number(item.rate, "rate", false);
      const discount = number(item.discountAmount, "discount");
      const gstRate = number(item.gstRate, "GST rate");
      const width = number(item.widthFeet, "width", false);
      const height = number(item.heightFeet, "height", false);

      if (gstRate > 28) {
        throw new ApiError(400, "GST rate cannot exceed 28%");
      }

      if (discount > quantity * rate) {
        throw new ApiError(400, "Discount cannot exceed subtotal");
      }

      if (width > 100 || height > 100) {
        throw new ApiError(400, "Invalid product dimensions");
      }

      const lineSubtotal = quantity * rate;
      const taxable = lineSubtotal - discount;
      const gst = (taxable * gstRate) / 100;
      const lineTotal = taxable + gst;

      const product = await findOrCreateProduct(client, item);

      const databaseItemId = String(item.databaseItemId || "").trim();
      const existingItem = databaseItemId ? oldItems.get(databaseItemId) : null;

      if (databaseItemId && !existingItem) {
        throw new ApiError(400, "Invalid purchase item ID");
      }

      let returnedQuantity = 0;
      let existingItemId = null;

      if (existingItem) {
        existingItemId = Number(existingItem.id);

        if (retainedIds.has(databaseItemId)) {
          throw new ApiError(400, "Duplicate purchase item ID");
        }

        retainedIds.add(databaseItemId);

        returnedQuantity = Number(existingItem.returned_quantity);

        const historyResult = await client.query(
          `SELECT
             COALESCE(
               (
                 SELECT SUM(amount)
                   FROM purchase_payments
                  WHERE purchase_item_id = $1
                    AND status = 'success'
               ), 0
             ) AS paid,
             EXISTS (
               SELECT 1
                 FROM purchase_return_items
                WHERE purchase_item_id = $1
             ) AS has_returns`,
          [existingItemId],
        );

        const alreadyPaid = Number(historyResult.rows[0].paid);
        const hasReturns = historyResult.rows[0].has_returns;

        if (quantity < returnedQuantity) {
          throw new ApiError(
            400,
            "Quantity cannot be less than already returned quantity",
          );
        }

        if (lineTotal + 0.001 < alreadyPaid) {
          throw new ApiError(
            400,
            `Item total cannot be less than its paid amount (${alreadyPaid.toFixed(2)})`,
          );
        }

        if (
          String(product.id) !== String(existingItem.product_id) &&
          (alreadyPaid > 0 || hasReturns)
        ) {
          throw new ApiError(
            400,
            "Product cannot be changed because payment or return history exists",
          );
        }

        const result = await client.query(
          `UPDATE purchase_items
              SET product_id = $1,
                  hsn_code = $2,
                  quantity = $3,
                  rate = $4,
                  gst_rate = $5,
                  taxable_value = $6,
                  gst_amount = $7,
                  line_total = $8,
                  product_name = $9,
                  discount_amount = $10,
                  width_ft = $11,
                  height_ft = $12
            WHERE id = $13
            RETURNING *`,
          [
            product.id,
            product.hsn_code || "",
            quantity,
            rate,
            gstRate,
            taxable,
            gst,
            lineTotal,
            product.name,
            discount,
            width,
            height,
            existingItemId,
          ],
        );

        savedItems.push(result.rows[0]);
      } else {
        const lineNo = nextLineNo++;

        const itemCode =
          `${prefix}-${oldPurchase.purchase_no}-ITEM-` +
          String(lineNo).padStart(3, "0");

        const result = await client.query(
          `INSERT INTO purchase_items
           (
             purchase_id,
             line_no,
             product_id,
             hsn_code,
             quantity,
             rate,
             gst_rate,
             taxable_value,
             gst_amount,
             line_total,
             item_code,
             product_name,
             discount_amount,
             returned_quantity,
             width_ft,
             height_ft
           )
           VALUES
           ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,0,$14,$15)
           RETURNING *`,
          [
            id,
            lineNo,
            product.id,
            product.hsn_code || "",
            quantity,
            rate,
            gstRate,
            taxable,
            gst,
            lineTotal,
            itemCode,
            product.name,
            discount,
            width,
            height,
          ],
        );

        savedItems.push(result.rows[0]);
      }

      subtotal += lineSubtotal;
      discountTotal += discount;
      taxableTotal += taxable;
      gstTotal += gst;
      grandTotal += lineTotal;
    }

    // Remove old items only when they have no payment or return history.
    for (const oldItem of oldItemsResult.rows) {
      if (retainedIds.has(String(oldItem.id))) continue;

      const historyResult = await client.query(
        `SELECT
           EXISTS (
             SELECT 1
               FROM purchase_payments
              WHERE purchase_item_id = $1
           )
           OR EXISTS (
             SELECT 1
               FROM purchase_return_items
              WHERE purchase_item_id = $1
           ) AS has_history`,
        [oldItem.id],
      );

      if (historyResult.rows[0].has_history) {
        throw new ApiError(
          400,
          `Cannot remove item ${oldItem.item_code}: payment or return history exists`,
        );
      }

      await client.query(`DELETE FROM purchase_items WHERE id = $1`, [
        oldItem.id,
      ]);
    }

    const cgst = Math.round((gstTotal / 2) * 100) / 100;
    const sgst = Math.round((gstTotal - cgst) * 100) / 100;
    const igst = 0;

    // Update purchase header. Existing paid amount is preserved.
    const updatedPurchaseResult = await client.query(
      `UPDATE purchases
          SET supplier_id = $1,
              supplier_invoice_no = $2,
              purchase_date = $3,
              subtotal = $4,
              discount_total = $5,
              taxable_value = $6,
              cgst_amount = $7,
              sgst_amount = $8,
              igst_amount = $9,
              grand_total = $10,
              status = $11,
              notes = $12,
              updated_at = NOW()
        WHERE id = $13
        RETURNING *`,
      [
        supplier.id,
        String(data.invoiceNumber || "").trim() || null,
        purchaseDate,
        subtotal,
        discountTotal,
        taxableTotal,
        cgst,
        sgst,
        igst,
        grandTotal,
        status,
        String(data.notes || "").trim() || null,
        id,
      ],
    );

    await client.query("COMMIT");

    return {
      purchase: updatedPurchaseResult.rows[0],
      supplier,
      businessAccount: account,
      items: savedItems,
      totals: {
        subtotal,
        discountTotal,
        taxableAmount: taxableTotal,
        gstAmount: gstTotal,
        cgstAmount: cgst,
        sgstAmount: sgst,
        igstAmount: igst,
        grandTotal,
      },
    };
  } catch (error) {
    await client.query("ROLLBACK");
    throw error;
  } finally {
    client.release();
  }
}

async function list(options = {}) {
  const allowedIds = options.businessAccountIds || [];

  const result = await db.query(
    `SELECT
        p.*,
        p.purchase_date::text AS purchase_date,
        ba.display_name AS business_account,
        s.name AS supplier_name,
        s.phone AS supplier_phone,
        s.address_line AS supplier_address,
        COALESCE(
          json_agg(
            json_build_object(
              'id', pi.id,
              'product_id', pi.product_id,
              'product_name', COALESCE(pi.product_name, pr.name),
              'item_code', pi.item_code,
              'quantity', pi.quantity,
              'rate', pi.rate,
              'discount_amount', pi.discount_amount,
              'gst_rate', pi.gst_rate,
              'taxable_value', pi.taxable_value,
              'gst_amount', pi.gst_amount,
              'line_total', pi.line_total,
              'returned_quantity', pi.returned_quantity,
              'width_ft', pi.width_ft,
              'height_ft', pi.height_ft,
              'payments',
                COALESCE(
                  (
                    SELECT json_agg(
                      json_build_object(
                        'id', pp.id,
                        'payment_no', pp.payment_no,
                        'amount', pp.amount,
                        'payment_date', pp.payment_date,
                        'method', pp.method,
                        'reference_no', pp.reference_no,
                        'notes', pp.notes
                      )
                      ORDER BY pp.payment_date, pp.id
                    )
                    FROM purchase_payments pp
                    WHERE pp.purchase_item_id = pi.id
                       AND pp.status = 'success'
                       AND pp.cancelled_at IS NULL
                  ),
                  '[]'::json
                )
            ) ORDER BY pi.line_no
          ) FILTER (WHERE pi.id IS NOT NULL),
          '[]'::json
        ) AS items
     FROM purchases p
     JOIN business_accounts ba ON ba.id = p.business_account_id
     JOIN suppliers s ON s.id = p.supplier_id
     LEFT JOIN purchase_items pi ON pi.purchase_id = p.id
     LEFT JOIN products pr ON pr.id = pi.product_id
     WHERE p.business_account_id = ANY($1::bigint[])
  AND p.deleted_at IS NULL
     GROUP BY p.id, ba.display_name, s.name, s.phone, s.address_line
     ORDER BY p.id ASC`,
    [allowedIds],
  );

  return result.rows;
}

// --------------------------------------------------
// GET ONE PURCHASE BY DATABASE ID
// --------------------------------------------------

async function getById(purchaseId, options = {}) {
  const id = Number(purchaseId);

  if (!Number.isInteger(id) || id <= 0) {
    throw new ApiError(400, "Invalid purchase ID");
  }

  const allowedIds = options.businessAccountIds || [];

  const result = await db.query(
    `SELECT
    p.*,
    p.purchase_date::text AS purchase_date_text,
    ba.display_name AS business_account,
        s.name AS supplier_name,
        s.phone AS supplier_phone,
        s.address_line AS supplier_address,
        COALESCE(
          json_agg(
            json_build_object(
              'id', pi.id,
              'product_id', pi.product_id,
              'product_name', COALESCE(pi.product_name, pr.name),
              'item_code', pi.item_code,
              'quantity', pi.quantity,
              'rate', pi.rate,
              'discount_amount', pi.discount_amount,
              'gst_rate', pi.gst_rate,
              'taxable_value', pi.taxable_value,
              'gst_amount', pi.gst_amount,
              'line_total', pi.line_total,
              'returned_quantity', pi.returned_quantity,
              'width_ft', pi.width_ft,
              'height_ft', pi.height_ft,
              'payments',
                COALESCE(
                  (
                    SELECT json_agg(
                      json_build_object(
                        'id', pp.id,
                        'payment_no', pp.payment_no,
                        'amount', pp.amount,
                        'payment_date', pp.payment_date,
                        'method', pp.method,
                        'reference_no', pp.reference_no,
                        'notes', pp.notes
                      )
                      ORDER BY pp.payment_date, pp.id
                    )
                    FROM purchase_payments pp
                    WHERE pp.purchase_item_id = pi.id
                      AND pp.status = 'success'
                      AND pp.cancelled_at IS NULL
                  ),
                  '[]'::json
                )
            ) ORDER BY pi.line_no
          ) FILTER (WHERE pi.id IS NOT NULL),
          '[]'::json
        ) AS items
     FROM purchases p
     JOIN business_accounts ba ON ba.id = p.business_account_id
     JOIN suppliers s ON s.id = p.supplier_id
     LEFT JOIN purchase_items pi ON pi.purchase_id = p.id
     LEFT JOIN products pr ON pr.id = pi.product_id
     WHERE p.id = $1
  AND p.business_account_id = ANY($2::bigint[])
  AND p.deleted_at IS NULL
     GROUP BY p.id, ba.display_name, s.name, s.phone, s.address_line`,
    [id, allowedIds],
  );

  if (!result.rows.length) {
    throw new ApiError(404, "Purchase not found or access denied");
  }

  return result.rows[0];
}

// --------------------------------------------------
// SOFT DELETE PURCHASE
// --------------------------------------------------

async function softDelete(purchaseId, options = {}) {
  const id = Number(purchaseId);

  if (!Number.isInteger(id) || id <= 0) {
    throw new ApiError(400, "Invalid purchase ID");
  }

  const allowedIds = options.businessAccountIds || [];
  const client = await db.pool.connect();

  try {
    await client.query("BEGIN");

    const existing = await client.query(
      `SELECT id, purchase_no, deleted_at
         FROM purchases
        WHERE id = $1
          AND business_account_id = ANY($2::bigint[])
        FOR UPDATE`,
      [id, allowedIds],
    );

    if (!existing.rows.length) {
      throw new ApiError(404, "Purchase not found or access denied");
    }

    if (existing.rows[0].deleted_at) {
      throw new ApiError(409, "Purchase is already deleted");
    }

    const result = await client.query(
      `UPDATE purchases
          SET deleted_at = NOW(),
              deleted_by = $1,
              updated_at = NOW()
        WHERE id = $2
        RETURNING id, purchase_no, deleted_at`,
      [options.userId || null, id],
    );

    await client.query("COMMIT");

    return {
      deleted: true,
      purchase: result.rows[0],
    };
  } catch (error) {
    await client.query("ROLLBACK");
    throw error;
  } finally {
    client.release();
  }
}

// --------------------------------------------------
// RECORD PURCHASE ITEM PAYMENTS
// --------------------------------------------------

async function recordPayments(purchaseId, data, options = {}) {
  const client = await db.pool.connect();

  try {
    await client.query("BEGIN");

    const id = Number(purchaseId);

    if (!Number.isInteger(id) || id <= 0) {
      throw new ApiError(400, "Invalid purchase ID");
    }

    const payments = data.payments;

    if (!Array.isArray(payments) || payments.length === 0) {
      throw new ApiError(400, "At least one payment is required");
    }

    const allowedIds = options.businessAccountIds || [];

    // Lock purchase to prevent concurrent overpayments.
    const purchaseResult = await client.query(
      `SELECT
          id,
          business_account_id,
          supplier_id,
          purchase_date,
          fiscal_year,
          status
       FROM purchases
       WHERE id = $1
         AND business_account_id = ANY($2::bigint[])
       FOR UPDATE`,
      [id, allowedIds],
    );

    if (!purchaseResult.rows.length) {
      throw new ApiError(404, "Purchase not found or access denied");
    }

    const purchase = purchaseResult.rows[0];

    if (purchase.status === "cancelled") {
      throw new ApiError(400, "Cannot pay for a cancelled purchase");
    }

    // Lock all items belonging to this purchase.
    const itemResult = await client.query(
      `SELECT id, line_total
         FROM purchase_items
        WHERE purchase_id = $1
        FOR UPDATE`,
      [id],
    );

    const itemMap = new Map(
      itemResult.rows.map((item) => [
        String(item.id),
        {
          id: item.id,
          lineTotal: Number(item.line_total),
        },
      ]),
    );

    const prepared = [];
    const requestedTotals = new Map();

    for (const payment of payments) {
      const itemId = String(payment.purchaseItemId || "");

      if (!itemMap.has(itemId)) {
        throw new ApiError(400, "Invalid purchase item for this purchase");
      }

      const amount = number(payment.amount, "payment amount", false);
      const roundedAmount = Math.round(amount * 100) / 100;

      if (!Number.isFinite(roundedAmount) || roundedAmount <= 0) {
        throw new ApiError(400, "Invalid payment amount");
      }

      const method = String(payment.method || "")
        .trim()
        .toLowerCase();

      const allowedMethods = ["cash", "upi", "bank_transfer", "cheque", "card"];

      if (!allowedMethods.includes(method)) {
        throw new ApiError(400, "Invalid payment method");
      }

      const paymentDate = normalizeDate(payment.paymentDate);

      const previousRequested = requestedTotals.get(itemId) || 0;

      requestedTotals.set(itemId, previousRequested + roundedAmount);

      prepared.push({
        itemId,
        amount: roundedAmount,
        method,
        paymentDate,
        referenceNo: String(payment.referenceNo || "").trim() || null,
        notes: String(payment.notes || "").trim() || null,
      });
    }

    // Validate total requested amount against each item's pending balance.
    for (const [itemId, requestedAmount] of requestedTotals.entries()) {
      const item = itemMap.get(itemId);

      const paidResult = await client.query(
        `SELECT COALESCE(SUM(amount), 0) AS paid
     FROM purchase_payments
    WHERE purchase_item_id = $1
      AND status = 'success'
      AND cancelled_at IS NULL`,
        [item.id],
      );

      const alreadyPaid = Number(paidResult.rows[0].paid);
      const pending = Math.max(item.lineTotal - alreadyPaid, 0);

      if (requestedAmount > pending + 0.001) {
        throw new ApiError(
          400,
          `Payment exceeds pending amount for purchase item ${itemId}. Pending: ${pending.toFixed(2)}`,
        );
      }
    }

    const savedPayments = [];

    for (const payment of prepared) {
      const fy = fiscalYear(payment.paymentDate);
      const sequenceResult = await client.query(
        `SELECT *
           FROM next_document_number($1, 'purchase_payment', $2)`,
        [purchase.business_account_id, fy],
      );

      if (!sequenceResult.rows.length) {
        throw new ApiError(500, "Unable to generate payment receipt number");
      }

      const sequence = sequenceResult.rows[0];

      const insertResult = await client.query(
        `INSERT INTO purchase_payments
         (
           business_account_id,
           sequence_id,
           seq_no,
           payment_no,
           fiscal_year,
           purchase_id,
           purchase_item_id,
           supplier_id,
           payment_date,
           amount,
           method,
           reference_no,
           notes,
           status,
           created_by
         )
         VALUES
         ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,'success',$14)
         RETURNING *`,
        [
          purchase.business_account_id,
          sequence.out_sequence_id,
          sequence.out_seq_no,
          sequence.out_doc_no,
          fy,
          purchase.id,
          payment.itemId,
          purchase.supplier_id,
          payment.paymentDate,
          payment.amount,
          payment.method,
          payment.referenceNo,
          payment.notes,
          options.userId || null,
        ],
      );

      savedPayments.push(insertResult.rows[0]);
    }

    const paidTotalResult = await client.query(
      `SELECT COALESCE(SUM(amount), 0) AS total_paid
     FROM purchase_payments
    WHERE purchase_id = $1
      AND status = 'success'
      AND cancelled_at IS NULL`,
      [purchase.id],
    );

    const totalPaid = Number(paidTotalResult.rows[0].total_paid);

    await client.query(
      `UPDATE purchases
      SET amount_paid = $1,
          updated_at = NOW()
    WHERE id = $2`,
      [totalPaid, purchase.id],
    );

    await client.query("COMMIT");

    return {
      purchaseId: purchase.id,
      payments: savedPayments,
      paymentCount: savedPayments.length,
    };
  } catch (error) {
    await client.query("ROLLBACK");
    throw error;
  } finally {
    client.release();
  }
}

// Lock an active purchase during return operations.
async function lockPurchase(client, purchaseId, businessAccountIds = []) {
  const id = Number(purchaseId);

  if (!Number.isSafeInteger(id) || id <= 0) {
    throw new ApiError(400, "Invalid purchase ID");
  }

  const allowedIds = Array.isArray(businessAccountIds)
    ? businessAccountIds
        .map(Number)
        .filter((value) => Number.isSafeInteger(value) && value > 0)
    : [];

  if (allowedIds.length === 0) {
    throw new ApiError(403, "Business account access is required");
  }

  const result = await client.query(
    `SELECT
        id,
        business_account_id,
        supplier_id,
        purchase_date,
        status
       FROM purchases
      WHERE id = $1
        AND business_account_id = ANY($2::bigint[])
        AND deleted_at IS NULL
      FOR UPDATE`,
    [id, allowedIds],
  );

  if (!result.rows.length) {
    throw ApiError.notFound("Purchase not found or access denied");
  }

  return result.rows[0];
}
module.exports = {
  create,
  update,
  list,
  getById,
  softDelete,
  lockPurchase,
  recordPayments,
};
