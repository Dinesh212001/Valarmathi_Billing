const db = require('../../config/db');
const ApiError = require('../../utils/ApiError');
const pay = require('../../utils/documentPayments');

const allowedStatuses = [
  'draft',
  'issued',
  'accepted',
  'converted',
  'cancelled',
];

function fiscalYear(date) {
  const d = new Date(`${date}T00:00:00`);
  const year = d.getFullYear();
  const start = d.getMonth() >= 3 ? year : year - 1;
  return `${start}-${String(start + 1).slice(-2)}`;
}

function number(value, fallback = 0) {
  const n = Number(value);
  return Number.isFinite(n) ? n : fallback;
}

function calculateItems(items, gstEnabled, gstRate) {
  if (!Array.isArray(items) || items.length === 0) {
    throw ApiError.badRequest(
      'At least one quotation item is required'
    );
  }

  let grossTotal = 0;
  let discountTotal = 0;
  let taxableTotal = 0;
  let cgstTotal = 0;
  let sgstTotal = 0;

  const calculated = items.map((item, index) => {
    const description = String(
      item.product || item.description || ''
    ).trim();

    const hsn = String(item.hsnSac || item.hsn || '').trim();
    const quantity = number(item.quantity);
    const rate = number(item.rate);
    const discount = number(item.discount);
    const gross = quantity * rate;

    if (
      !description ||
      quantity <= 0 ||
      rate < 0 ||
      discount < 0 ||
      discount > gross
    ) {
      throw ApiError.badRequest(
        `Invalid quotation item at row ${index + 1}`
      );
    }

    const taxable = gross - discount;

    const lineAdvance = Math.min(
      Math.max(number(item.lineAdvance), 0),
      discount
    );

    const lineRent = Math.max(number(item.lineRent), 0);
    const lineNote = String(item.lineNote || '').slice(0, 200);
    const lineColor = String(item.lineColor || '').slice(0, 60);

    const taxRate = gstEnabled ? gstRate : 0;
    const tax = taxable * taxRate / 100;
    const cgst = tax / 2;
    const sgst = tax / 2;

    grossTotal += gross;
    discountTotal += discount;
    taxableTotal += taxable;
    cgstTotal += cgst;
    sgstTotal += sgst;

    return {
      description,
      hsn,
      quantity,
      rate,
      discountPct: gross > 0 ? discount / gross * 100 : 0,
      lineDiscount: discount - lineAdvance,
      lineAdvance,
      lineRent,
      lineNote,
      lineColor,
      gstRate: taxRate,
      taxable,
      cgst,
      sgst,
      igst: 0,
      total: taxable + tax,
    };
  });

  return {
    items: calculated,
    subtotal: grossTotal,
    discountTotal,
    taxableTotal,
    cgstTotal,
    sgstTotal,
    grandTotal: taxableTotal + cgstTotal + sgstTotal,
  };
}

async function insertItems(client, quotationId, items) {
  for (let i = 0; i < items.length; i++) {
    const item = items[i];

    const productResult = await client.query(
      `SELECT id
         FROM products
        WHERE LOWER(name) = LOWER($1)
        LIMIT 1`,
      [item.description]
    );

    await client.query(
      `INSERT INTO quotation_items
        (
          quotation_id,
          line_no,
          product_id,
          description,
          hsn_code,
          quantity,
          unit,
          rate,
          discount_pct,
          gst_rate,
          taxable_value,
          cgst_amount,
          sgst_amount,
          igst_amount,
          line_total,
          line_discount,
          line_advance,
          line_rent,
          line_note,
          line_color
        )
       VALUES
        ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,
         $11,$12,$13,$14,$15,$16,$17,$18,$19,$20)`,
      [
        quotationId,
        i + 1,
        productResult.rows[0]?.id || null,
        item.description,
        item.hsn || null,
        item.quantity,
        'Pc(s)',
        item.rate,
        item.discountPct,
        item.gstRate,
        item.taxable,
        item.cgst,
        item.sgst,
        item.igst,
        item.total,
        item.lineDiscount,
        item.lineAdvance,
        item.lineRent,
        item.lineNote,
        item.lineColor,
      ]
    );
  }
}

async function validateReferences(
  client,
  accountId,
  partyId,
  salesOrderId
) {
  const party = await client.query(
    `SELECT id
       FROM parties
      WHERE id = $1
        AND party_type = 'customer'
        AND is_active = TRUE`,
    [partyId]
  );

  if (!party.rows.length) {
    throw ApiError.badRequest('Valid customer is required');
  }

  if (salesOrderId) {
    const order = await client.query(
      `SELECT id
         FROM sales_orders
        WHERE id = $1
          AND business_account_id = $2`,
      [salesOrderId, accountId]
    );

    if (!order.rows.length) {
      throw ApiError.badRequest(
        'Sales Order not found in this account'
      );
    }
  }
}

function validatePayload(data) {
  const quotationDate = data.quotationDate || data.date;
  const partyId = Number(data.partyId);
  const gstRate = number(data.gstRate);

  if (
    !quotationDate ||
    !/^\d{4}-\d{2}-\d{2}$/.test(quotationDate)
  ) {
    throw ApiError.badRequest(
      'Valid quotation date (YYYY-MM-DD) is required'
    );
  }

  if (!Number.isInteger(partyId) || partyId <= 0) {
    throw ApiError.badRequest('Customer partyId is required');
  }

  if (gstRate < 0 || gstRate > 100) {
    throw ApiError.badRequest('Invalid GST rate');
  }

  const status = data.status || 'draft';

  if (!allowedStatuses.includes(status)) {
    throw ApiError.badRequest('Invalid quotation status');
  }

  const totals = calculateItems(
    data.items,
    data.includeGst === true,
    gstRate
  );

  const additionalRent = number(data.additionalRent);

  if (additionalRent < 0) {
    throw ApiError.badRequest(
      'Additional rent cannot be negative'
    );
  }

  return {
    quotationDate,
    validUntil:
      data.validUntil && data.validUntil !== 'Not specified'
        ? data.validUntil
        : null,
    partyId,
    salesOrderId: data.salesOrderId
      ? Number(data.salesOrderId)
      : null,
    priceMode:
      data.showPrices === false ? 'without_price' : 'with_price',
    gstEnabled: data.includeGst === true,
    status,
    additionalRent,
    notes: data.notes || null,
    terms: data.terms || null,
    bankAccountId: data.bankAccountId || null,
    payment: pay.readPaymentInput(data),
    totals: {
      ...totals,
      grandTotal: totals.grandTotal + additionalRent,
    },
  };
}

exports.list = async ({ accountIds, user }) => {
  const { rows } = await db.query(
    `SELECT
        q.id,
        q.quotation_no AS "quotationNo",
        q.quotation_date AS "quotationDate",
        q.valid_until AS "validUntil",
        q.price_mode AS "priceMode",
        q.gst_enabled AS "gstEnabled",
        q.grand_total AS "grandTotal",
        q.advance_amount AS "paidAmount",
        q.bank_account_id AS "bankAccountId",
        q.status,
        pt.name AS "customerName",
        ba.code AS "account",
        ba.display_name AS "accountName",
        CASE
          WHEN $2::boolean THEN u.full_name
          ELSE NULL
        END AS "createdBy"
       FROM quotations q
       JOIN parties pt
         ON pt.id = q.party_id
       JOIN business_accounts ba
         ON ba.id = q.business_account_id
       LEFT JOIN users u
         ON u.id = q.created_by
      WHERE q.business_account_id = ANY($1)
      ORDER BY q.id DESC
      LIMIT 100`,
    [accountIds, Boolean(user?.isOwner)]
  );

  if (!user?.isOwner) {
    rows.forEach(row => delete row.createdBy);
  }

  return rows;
};

exports.getById = async ({ id, accountIds, user }) => {
  const result = await db.query(
    `SELECT
        q.id,
        q.quotation_no AS "quotationNo",
        q.fiscal_year AS "fiscalYear",
        q.quotation_date AS "quotationDate",
        q.valid_until AS "validUntil",
        q.price_mode AS "priceMode",
        q.gst_enabled AS "gstEnabled",
        q.party_id AS "partyId",
        q.sales_order_id AS "salesOrderId",
        q.subtotal,
        q.discount_total AS "discountTotal",
        q.taxable_value AS "taxableValue",
        q.cgst_amount AS "cgstAmount",
        q.sgst_amount AS "sgstAmount",
        q.igst_amount AS "igstAmount",
        q.additional_rent AS "additionalRent",
        q.grand_total AS "grandTotal",
        q.advance_amount AS "advanceAmount",
        q.advance_amount AS "paidAmount",
        q.bank_account_id AS "bankAccountId",
        (
          SELECT p.method
            FROM payments p
           WHERE p.quotation_id = q.id
             AND p.status = 'success'
           ORDER BY p.id DESC
           LIMIT 1
        ) AS "paymentMethod",
        CASE
          WHEN q.advance_amount <= 0 THEN 'unpaid'
          WHEN q.advance_amount >= q.grand_total THEN 'paid'
          ELSE 'partial'
        END AS "paymentStatus",
        q.status,
        q.terms,
        q.notes,
        pt.name AS "customerName",
        pt.address_line AS "customerAddress",
        CASE
          WHEN $3::boolean THEN u.full_name
          ELSE NULL
        END AS "createdBy"
       FROM quotations q
       JOIN parties pt
         ON pt.id = q.party_id
       LEFT JOIN users u
         ON u.id = q.created_by
      WHERE q.id = $1
        AND q.business_account_id = ANY($2)`,
    [id, accountIds, Boolean(user?.isOwner)]
  );

  if (!result.rows.length) return null;

  const items = await db.query(
    `SELECT
        id,
        product_id AS "productId",
        description AS product,
        hsn_code AS "hsnSac",
        quantity,
        unit,
        rate,
        discount_pct AS "discountPct",
        gst_rate AS "gstRate",
        taxable_value AS "taxableValue",
        cgst_amount AS "cgstAmount",
        sgst_amount AS "sgstAmount",
        igst_amount AS "igstAmount",
        line_total AS "lineTotal",
        line_discount AS "lineDiscount",
        line_advance AS "lineAdvance",
        line_rent AS "lineRent",
        line_note AS "lineNote",
        line_color AS "lineColor"
       FROM quotation_items
      WHERE quotation_id = $1
      ORDER BY line_no`,
    [id]
  );

  const quotation = {
    ...result.rows[0],
    items: items.rows,
  };

  if (!user?.isOwner) {
    delete quotation.createdBy;
  }

  return quotation;
};

exports.create = async ({ data, user, accountId }) => {
  // One selected account is required for creating a quotation.
  if (!Number.isInteger(accountId) || accountId <= 0) {
    throw ApiError.badRequest(
      'Select one account to create a quotation'
    );
  }

  const payload = validatePayload(data);
  const client = await db.pool.connect();

  try {
    await client.query('BEGIN');

    await validateReferences(
      client,
      accountId,
      payload.partyId,
      payload.salesOrderId
    );

    await pay.assertBankAccount(
      client,
      payload.bankAccountId
    );

    const fy = fiscalYear(payload.quotationDate);

    const seq = await client.query(
      'SELECT * FROM next_document_number($1,$2,$3)',
      [accountId, 'quotation', fy]
    );

    if (!seq.rows.length) {
      throw new Error('Quotation number could not be generated');
    }

    const numberRow = seq.rows[0];
    const t = payload.totals;

    const inserted = await client.query(
      `INSERT INTO quotations
        (
          business_account_id,
          sequence_id,
          seq_no,
          quotation_no,
          fiscal_year,
          party_id,
          sales_order_id,
          quotation_date,
          valid_until,
          price_mode,
          gst_enabled,
          party_display_mode,
          subtotal,
          discount_total,
          taxable_value,
          cgst_amount,
          sgst_amount,
          igst_amount,
          additional_rent,
          round_off,
          grand_total,
          advance_amount,
          status,
          terms,
          notes,
          created_by,
          bank_account_id
        )
       VALUES
        (
          $1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,
          'full',$12,$13,$14,$15,$16,0,$17,0,$18,0,
          $19,$20,$21,$22,$23
        )
       RETURNING id`,
      [
        accountId,
        numberRow.out_sequence_id,
        numberRow.out_seq_no,
        numberRow.out_doc_no,
        fy,
        payload.partyId,
        payload.salesOrderId,
        payload.quotationDate,
        payload.validUntil,
        payload.priceMode,
        payload.gstEnabled,
        t.subtotal,
        t.discountTotal,
        t.taxableTotal,
        t.cgstTotal,
        t.sgstTotal,
        payload.additionalRent,
        t.grandTotal,
        payload.status,
        payload.terms,
        payload.notes,
        user.id,
        payload.bankAccountId,
      ]
    );

    await insertItems(
      client,
      inserted.rows[0].id,
      t.items
    );

    await pay.syncQuotationAdvance(client, {
      accountId,
      quotationId: inserted.rows[0].id,
      partyId: payload.partyId,
      grandTotal: t.grandTotal,
      status: payload.status,
      bankAccountId: payload.bankAccountId,
      input: payload.payment,
      userId: user.id,
    });

    await client.query('COMMIT');

    return exports.getById({
      id: inserted.rows[0].id,
      accountIds: [accountId],
      user,
    });
  } catch (error) {
    await client.query('ROLLBACK');
    throw error;
  } finally {
    client.release();
  }
};

exports.update = async ({ id, data, user, accountIds }) => {
  const payload = validatePayload(data);
  const client = await db.pool.connect();

  try {
    await client.query('BEGIN');

    const existing = await client.query(
      `SELECT
          id,
          business_account_id,
          fiscal_year
         FROM quotations
        WHERE id = $1
          AND business_account_id = ANY($2)
        FOR UPDATE`,
      [id, accountIds]
    );

    if (!existing.rows.length) {
      throw ApiError.notFound('Quotation not found');
    }

    const current = existing.rows[0];

    if (
      fiscalYear(payload.quotationDate) !==
      current.fiscal_year
    ) {
      throw ApiError.badRequest(
        'Quotation date cannot be changed to another financial year'
      );
    }

    await validateReferences(
      client,
      Number(current.business_account_id),
      payload.partyId,
      payload.salesOrderId
    );

    await pay.assertBankAccount(
      client,
      payload.bankAccountId
    );

    const t = payload.totals;

    await client.query(
      `UPDATE quotations SET
         party_id = $2,
         sales_order_id = $3,
         quotation_date = $4,
         valid_until = $5,
         price_mode = $6,
         gst_enabled = $7,
         subtotal = $8,
         discount_total = $9,
         taxable_value = $10,
         cgst_amount = $11,
         sgst_amount = $12,
         igst_amount = 0,
         additional_rent = $13,
         grand_total = $14,
         status = $15,
         terms = $16,
         notes = $17,
         bank_account_id = $18,
         updated_at = NOW()
       WHERE id = $1`,
      [
        id,
        payload.partyId,
        payload.salesOrderId,
        payload.quotationDate,
        payload.validUntil,
        payload.priceMode,
        payload.gstEnabled,
        t.subtotal,
        t.discountTotal,
        t.taxableTotal,
        t.cgstTotal,
        t.sgstTotal,
        payload.additionalRent,
        t.grandTotal,
        payload.status,
        payload.terms,
        payload.notes,
        payload.bankAccountId,
      ]
    );

    await client.query(
      'DELETE FROM quotation_items WHERE quotation_id = $1',
      [id]
    );

    await insertItems(client, id, t.items);

    await pay.syncQuotationAdvance(client, {
      accountId: Number(current.business_account_id),
      quotationId: Number(id),
      partyId: payload.partyId,
      grandTotal: t.grandTotal,
      status: payload.status,
      bankAccountId: payload.bankAccountId,
      input: payload.payment,
      userId: user.id,
    });

    await client.query('COMMIT');

    return exports.getById({
      id,
      accountIds,
      user,
    });
  } catch (error) {
    await client.query('ROLLBACK');
    throw error;
  } finally {
    client.release();
  }
};

exports.remove = async ({ id, accountIds, userId }) => {
  // Only the latest quotation in a sequence can be deleted.
  // Older quotations must be cancelled instead.
  const client = await db.pool.connect();

  try {
    await client.query('BEGIN');

    const existing = await client.query(
      `SELECT id
         FROM quotations
        WHERE id = $1
          AND business_account_id = ANY($2)
        FOR UPDATE`,
      [id, accountIds]
    );

    if (!existing.rows.length) {
      throw ApiError.notFound('Quotation not found');
    }

    const linkedInvoice = await client.query(
      `SELECT 1
         FROM invoices
        WHERE quotation_id = $1
        LIMIT 1`,
      [id]
    );

    if (linkedInvoice.rows.length) {
      throw ApiError.conflict(
        'This quotation is linked to an invoice and cannot be deleted'
      );
    }

    const latest = await client.query(
      `SELECT
          (q.seq_no = s.last_number) AS is_latest,
          q.quotation_no
         FROM quotations q
         JOIN document_sequences s
           ON s.id = q.sequence_id
        WHERE q.id = $1`,
      [id]
    );

    if (
      latest.rows.length &&
      !latest.rows[0].is_latest
    ) {
      throw ApiError.conflict(
        `Only the latest quotation can be deleted. Set ${latest.rows[0].quotation_no} to Cancelled instead.`
      );
    }

    await client.query(
      `DELETE FROM payment_allocations
        WHERE payment_id IN (
          SELECT id
            FROM payments
           WHERE quotation_id = $1
        )`,
      [id]
    );

    await client.query(
      'DELETE FROM payments WHERE quotation_id = $1',
      [id]
    );

    await client.query(
      'SELECT delete_latest_quotation($1,$2,$3)',
      [
        id,
        userId,
        'Deleted from Quotations screen',
      ]
    );

    await client.query('COMMIT');

    return {
      id: Number(id),
      deleted: true,
    };
  } catch (error) {
    await client.query('ROLLBACK');

    if (error && error.code === 'P0001') {
      throw ApiError.conflict(
        String(
          error.message || 'Quotation cannot be deleted'
        )
      );
    }

    throw error;
  } finally {
    client.release();
  }
};