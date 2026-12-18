const db = require('../../config/db');
const ApiError = require('../../utils/ApiError');
const pay = require('../../utils/documentPayments');
const settings = require('../settings/settings.service');

const allowedStatuses = ['draft', 'issued', 'cancelled'];

function fiscalYear(date) {
  const d = new Date(`${date}T00:00:00`);
  const year = d.getFullYear();
  const start = d.getMonth() >= 3 ? year : year - 1;
  return `${start}-${String(start + 1).slice(-2)}`;
}

function num(value, fallback = 0) {
  const n = Number(value);
  return Number.isFinite(n) ? n : fallback;
}

function calculateItems(items, supplyType) {
  if (!Array.isArray(items) || items.length === 0) {
    throw ApiError.badRequest('At least one invoice item is required');
  }

  let grossTotal = 0;
  let discountTotal = 0;
  let taxableTotal = 0;
  let cgstTotal = 0;
  let sgstTotal = 0;
  let igstTotal = 0;

  const calculated = items.map((item, index) => {
    const description = String(
      item.product || item.description || ''
    ).trim();

    const hsn = String(item.hsnSac || item.hsn || '').trim();
    const quantity = num(item.quantity);
    const rate = num(item.rate);
    const discount = num(item.discount);
    const gstRate = num(item.gstRate, 18);
    const gross = quantity * rate;

    if (
      !description ||
      !hsn ||
      quantity <= 0 ||
      rate < 0 ||
      discount < 0 ||
      discount > gross ||
      gstRate < 0 ||
      gstRate > 100
    ) {
      throw ApiError.badRequest(
        `Invalid invoice item at row ${index + 1}`
      );
    }

    const taxable = gross - discount;
    const lineAdvance = Math.min(
      Math.max(num(item.lineAdvance), 0),
      discount
    );

    const lineRent = Math.max(num(item.lineRent), 0);
    const lineNote = String(item.lineNote || '').slice(0, 200);
    const lineColor = String(item.lineColor || '').slice(0, 60);
    const tax = taxable * gstRate / 100;

    const cgst = supplyType === 'intra_state' ? tax / 2 : 0;
    const sgst = supplyType === 'intra_state' ? tax / 2 : 0;
    const igst = supplyType === 'inter_state' ? tax : 0;

    grossTotal += gross;
    discountTotal += discount;
    taxableTotal += taxable;
    cgstTotal += cgst;
    sgstTotal += sgst;
    igstTotal += igst;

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
      gstRate,
      taxable,
      cgst,
      sgst,
      igst,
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
    igstTotal,
  };
}

function validatePayload(data) {
  const invoiceDate = data.invoiceDate;
  const partyId = Number(data.partyId);
  const supplyType = data.supplyType || 'intra_state';
  const status = data.status || 'draft';

  if (!invoiceDate || !/^\d{4}-\d{2}-\d{2}$/.test(invoiceDate)) {
    throw ApiError.badRequest(
      'Valid invoice date (YYYY-MM-DD) is required'
    );
  }

  if (!Number.isInteger(partyId) || partyId <= 0) {
    throw ApiError.badRequest('Customer partyId is required');
  }

  if (!['intra_state', 'inter_state'].includes(supplyType)) {
    throw ApiError.badRequest('Invalid supply type');
  }

  if (!allowedStatuses.includes(status)) {
    throw ApiError.badRequest(
      'Invoice status must be draft, issued or cancelled'
    );
  }

  const additionalRent = num(data.additionalRent);
  const earlierAdvance = num(data.earlierAdvance);

  if (additionalRent < 0 || earlierAdvance < 0) {
    throw ApiError.badRequest(
      'Rent and advance cannot be negative'
    );
  }

  const totals = calculateItems(data.items, supplyType);
  const roundOff = num(data.roundOff);

  const grandTotal =
    totals.taxableTotal +
    totals.cgstTotal +
    totals.sgstTotal +
    totals.igstTotal +
    additionalRent +
    roundOff;

  if (grandTotal < 0) {
    throw ApiError.badRequest('Invoice total cannot be negative');
  }

  return {
    invoiceDate,
    partyId,
    salesOrderId: data.salesOrderId
      ? Number(data.salesOrderId)
      : null,
    quotationId: data.quotationId
      ? Number(data.quotationId)
      : null,
    supplyType,
    placeOfSupply: data.placeOfSupply || null,
    partyDisplayMode: data.partyDisplayMode || 'full',
    poNo: data.poNo || null,
    poDate: data.poDate || null,
    lrNo: data.lrNo || null,
    lrDate: data.lrDate || null,
    dispatchedThru: data.dispatchedThru || null,
    vehicleNo: data.vehicleNo || null,
    ewayBillNo: data.ewayBillNo || null,
    ewayBillDate: data.ewayBillDate || null,
    additionalRent,
    earlierAdvance,
    roundOff,
    status,
    terms: data.terms || null,
    notes: data.notes || null,
    bankAccountId: data.bankAccountId || null,
    payment: pay.readPaymentInput(data),
    totals: { ...totals, grandTotal },
  };
}

async function validateReferences(client, accountId, payload) {
  const party = await client.query(
    `SELECT id
       FROM parties
      WHERE id=$1
        AND party_type='customer'
        AND is_active=TRUE`,
    [payload.partyId]
  );

  if (!party.rows.length) {
    throw ApiError.badRequest('Valid customer is required');
  }

  if (payload.salesOrderId) {
    const order = await client.query(
      `SELECT id
         FROM sales_orders
        WHERE id=$1
          AND business_account_id=$2`,
      [payload.salesOrderId, accountId]
    );

    if (!order.rows.length) {
      throw ApiError.badRequest(
        'Sales Order not found in this account'
      );
    }
  }

  if (payload.quotationId) {
    const quotation = await client.query(
      `SELECT id
         FROM quotations
        WHERE id=$1
          AND business_account_id=$2`,
      [payload.quotationId, accountId]
    );

    if (!quotation.rows.length) {
      throw ApiError.badRequest(
        'Quotation not found in this account'
      );
    }
  }
}

async function insertItems(client, invoiceId, items) {
  for (let i = 0; i < items.length; i++) {
    const item = items[i];

    const product = await client.query(
      `SELECT id
         FROM products
        WHERE LOWER(name)=LOWER($1)
        LIMIT 1`,
      [item.description]
    );

    await client.query(
      `INSERT INTO invoice_items
        (
          invoice_id, line_no, product_id, description, hsn_code,
          quantity, unit, rate, discount_pct, gst_rate,
          taxable_value, cgst_amount, sgst_amount, igst_amount,
          line_total, line_discount, line_advance, line_rent, line_note, line_color
        )
       VALUES
        ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,
         $11,$12,$13,$14,$15,$16,$17,$18,$19,$20)`,
      [
        invoiceId,
        i + 1,
        product.rows[0]?.id || null,
        item.description,
        item.hsn,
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

exports.list = async ({ accountIds, user }) => {
  const { rows } = await db.query(
    `SELECT
        i.id,
        i.invoice_no AS "invoiceNo",
        i.invoice_date AS "invoiceDate",
        i.grand_total AS "grandTotal",
        i.status,
        i.delivered_at AS "deliveredAt",
        i.bank_account_id AS "bankAccountId",
        ps.paid_amount AS "paidAmount",
        ps.payment_status AS "paymentStatus",
        i.supply_type AS "supplyType",
        pt.name AS "customerName",
        ba.code AS "account",
        ba.display_name AS "accountName",
        CASE
          WHEN $2::boolean THEN u.full_name
          ELSE NULL
        END AS "createdBy"
       FROM invoices i
       JOIN parties pt ON pt.id=i.party_id
       JOIN business_accounts ba
         ON ba.id=i.business_account_id
       JOIN v_invoice_payment_status ps
         ON ps.invoice_id=i.id
       LEFT JOIN users u ON u.id=i.created_by
      WHERE i.business_account_id=ANY($1)
      ORDER BY i.id DESC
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
        i.id,
        i.invoice_no AS "invoiceNo",
        i.fiscal_year AS "fiscalYear",
        i.invoice_date AS "invoiceDate",
        i.supply_type AS "supplyType",
        i.place_of_supply AS "placeOfSupply",
        i.party_display_mode AS "partyDisplayMode",
        i.party_id AS "partyId",
        i.sales_order_id AS "salesOrderId",
        i.quotation_id AS "quotationId",
        i.po_no AS "poNo",
        i.po_date AS "poDate",
        i.lr_no AS "lrNo",
        i.lr_date AS "lrDate",
        i.dispatched_thru AS "dispatchedThru",
        i.vehicle_no AS "vehicleNo",
        i.eway_bill_no AS "ewayBillNo",
        i.eway_bill_date AS "ewayBillDate",
        i.subtotal,
        i.discount_total AS "discountTotal",
        i.taxable_value AS "taxableValue",
        i.cgst_amount AS "cgstAmount",
        i.sgst_amount AS "sgstAmount",
        i.igst_amount AS "igstAmount",
        i.additional_rent AS "additionalRent",
        i.round_off AS "roundOff",
        i.grand_total AS "grandTotal",
        i.advance_adjusted AS "earlierAdvance",
        i.bank_account_id AS "bankAccountId",
        ps.paid_amount AS "paidAmount",
        ps.payment_status AS "paymentStatus",
        (
          SELECT p.method
            FROM payment_allocations pa
            JOIN payments p ON p.id=pa.payment_id
           WHERE pa.invoice_id=i.id
             AND p.status='success'
           ORDER BY p.id DESC
           LIMIT 1
        ) AS "paymentMethod",
        i.status,
        i.terms,
        i.notes,
        i.delivered_at AS "deliveredAt",
        pt.name AS "customerName",
        pt.gstin AS "customerGstin",
        pt.address_line AS "billingAddress",
        CASE
          WHEN $3::boolean THEN u.full_name
          ELSE NULL
        END AS "createdBy"
       FROM invoices i
       JOIN parties pt ON pt.id=i.party_id
       JOIN v_invoice_payment_status ps ON ps.invoice_id=i.id
       LEFT JOIN users u ON u.id=i.created_by
      WHERE i.id=$1
        AND i.business_account_id=ANY($2)`,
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
       FROM invoice_items
      WHERE invoice_id=$1
      ORDER BY line_no`,
    [id]
  );

  const invoice = {
    ...result.rows[0],
    items: items.rows,
  };

  if (!user?.isOwner) {
    delete invoice.createdBy;
  }

  return invoice;
};

exports.create = async ({ data, user, accountId }) => {
  if (!Number.isInteger(accountId) || accountId <= 0) {
    throw ApiError.badRequest(
      'Select one account to create an invoice'
    );
  }

  const payload = validatePayload(data);
  const client = await db.pool.connect();

  try {
    await client.query('BEGIN');

    await validateReferences(client, accountId, payload);
    await pay.assertBankAccount(client, payload.bankAccountId);

    const fy = fiscalYear(payload.invoiceDate);
    // Invoice number follows Settings > Invoice numbering (prefix / next number / padding).
    const alloc = await settings.allocateNextInvoiceNumber(client, accountId);
    const n = {
      out_sequence_id: null,
      out_seq_no: alloc.seqNo,
      out_doc_no: alloc.invoiceNo,
    };
    const t = payload.totals;

    const inserted = await client.query(
      `INSERT INTO invoices
        (
          business_account_id, sequence_id, seq_no,
          invoice_no, fiscal_year, party_id, sales_order_id,
          quotation_id, invoice_date, supply_type, place_of_supply,
          party_display_mode, po_no, po_date, lr_no, lr_date,
          dispatched_thru, vehicle_no, eway_bill_no, eway_bill_date,
          subtotal, discount_total, taxable_value, cgst_amount,
          sgst_amount, igst_amount, additional_rent, round_off,
          grand_total, advance_adjusted, status, terms, notes,
          created_by, bank_account_id
        )
       VALUES
        (
          $1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,
          $13,$14,$15,$16,$17,$18,$19,$20,$21,$22,$23,$24,
          $25,$26,$27,$28,$29,$30,$31,$32,$33,$34,$35
        )
       RETURNING id`,
      [
        accountId,
        n.out_sequence_id,
        n.out_seq_no,
        n.out_doc_no,
        fy,
        payload.partyId,
        payload.salesOrderId,
        payload.quotationId,
        payload.invoiceDate,
        payload.supplyType,
        payload.placeOfSupply,
        payload.partyDisplayMode,
        payload.poNo,
        payload.poDate,
        payload.lrNo,
        payload.lrDate,
        payload.dispatchedThru,
        payload.vehicleNo,
        payload.ewayBillNo,
        payload.ewayBillDate,
        t.subtotal,
        t.discountTotal,
        t.taxableTotal,
        t.cgstTotal,
        t.sgstTotal,
        t.igstTotal,
        payload.additionalRent,
        payload.roundOff,
        t.grandTotal,
        payload.earlierAdvance,
        payload.status,
        payload.terms,
        payload.notes,
        user.id,
        payload.bankAccountId,
      ]
    );

    await insertItems(client, inserted.rows[0].id, t.items);

    await pay.syncInvoicePayment(client, {
      accountId,
      invoiceId: inserted.rows[0].id,
      partyId: payload.partyId,
      grandTotal: t.grandTotal,
      advance: payload.earlierAdvance,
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
      `SELECT id, business_account_id, fiscal_year, invoice_no, delivered_at
         FROM invoices
        WHERE id=$1
          AND business_account_id=ANY($2)
        FOR UPDATE`,
      [id, accountIds]
    );

    if (!existing.rows.length) {
      throw ApiError.notFound('Invoice not found');
    }

    const current = existing.rows[0];

    if (fiscalYear(payload.invoiceDate) !== current.fiscal_year) {
      throw ApiError.badRequest(
        'Invoice date cannot be changed to another financial year'
      );
    }

    await validateReferences(
      client,
      Number(current.business_account_id),
      payload
    );

    await pay.assertBankAccount(client, payload.bankAccountId);

    const t = payload.totals;

    await client.query(
      `UPDATE invoices SET
         party_id=$2,
         sales_order_id=$3,
         quotation_id=$4,
         invoice_date=$5,
         supply_type=$6,
         place_of_supply=$7,
         party_display_mode=$8,
         po_no=$9,
         po_date=$10,
         lr_no=$11,
         lr_date=$12,
         dispatched_thru=$13,
         vehicle_no=$14,
         eway_bill_no=$15,
         eway_bill_date=$16,
         subtotal=$17,
         discount_total=$18,
         taxable_value=$19,
         cgst_amount=$20,
         sgst_amount=$21,
         igst_amount=$22,
         additional_rent=$23,
         round_off=$24,
         grand_total=$25,
         advance_adjusted=$26,
         status=$27,
         terms=$28,
         notes=$29,
         bank_account_id=$30,
         updated_at=NOW()
       WHERE id=$1`,
      [
        id,
        payload.partyId,
        payload.salesOrderId,
        payload.quotationId,
        payload.invoiceDate,
        payload.supplyType,
        payload.placeOfSupply,
        payload.partyDisplayMode,
        payload.poNo,
        payload.poDate,
        payload.lrNo,
        payload.lrDate,
        payload.dispatchedThru,
        payload.vehicleNo,
        payload.ewayBillNo,
        payload.ewayBillDate,
        t.subtotal,
        t.discountTotal,
        t.taxableTotal,
        t.cgstTotal,
        t.sgstTotal,
        t.igstTotal,
        payload.additionalRent,
        payload.roundOff,
        t.grandTotal,
        payload.earlierAdvance,
        payload.status,
        payload.terms,
        payload.notes,
        payload.bankAccountId,
      ]
    );

    await client.query(
      'DELETE FROM invoice_items WHERE invoice_id=$1',
      [id]
    );

    await insertItems(client, id, t.items);

    await pay.syncInvoicePayment(client, {
      accountId: Number(current.business_account_id),
      invoiceId: Number(id),
      partyId: payload.partyId,
      grandTotal: t.grandTotal,
      advance: payload.earlierAdvance,
      status: payload.status,
      bankAccountId: payload.bankAccountId,
      input: payload.payment,
      userId: user.id,
    });

    if (current.delivered_at) {
      // stock follows the edited lines (or comes back when the invoice is cancelled)
      await reverseStock(client, id, current.invoice_no, user.id, 'edited');
      if (payload.status === 'cancelled') {
        await client.query('UPDATE invoices SET delivered_at=NULL, delivered_by=NULL WHERE id=$1', [id]);
      } else {
        await issueStock(client, id, Number(current.business_account_id), current.invoice_no, user.id);
      }
    }

    await client.query('COMMIT');

    return exports.getById({ id, accountIds, user });
  } catch (error) {
    await client.query('ROLLBACK');
    throw stockError(error);
  } finally {
    client.release();
  }
};

// ---------------------------------------------------------------- delivery / stock
function stockError(error) {
  if (error && (error.constraint === 'account_stock_quantity_check' ||
      (error.code === 'P0001' && /insufficient stock/i.test(String(error.message))))) {
    return ApiError.conflict('Not enough stock in this account to deliver this invoice. Check Inventory.');
  }
  return error;
}

async function issueStock(client, invoiceId, accountId, invoiceNo, userId) {
  await client.query(
    `INSERT INTO stock_movements
       (business_account_id, product_id, movement_type, quantity, ref_type, ref_id, notes, created_by)
     SELECT $2, product_id, 'sale_out', -SUM(quantity), 'invoice', $1, $3, $4
       FROM invoice_items
      WHERE invoice_id=$1 AND product_id IS NOT NULL
      GROUP BY product_id`,
    [invoiceId, accountId, 'Invoice ' + invoiceNo + ' delivered', userId]
  );
}

// Puts back whatever this invoice has taken out so far (sale_out minus earlier reversals).
async function reverseStock(client, invoiceId, invoiceNo, userId, why) {
  await client.query(
    `INSERT INTO stock_movements
       (business_account_id, product_id, movement_type, quantity, ref_type, ref_id, notes, created_by)
     SELECT business_account_id, product_id, 'reversal', -SUM(quantity), 'invoice', $1, $2, $3
       FROM stock_movements
      WHERE ref_type='invoice' AND ref_id=$1 AND movement_type IN ('sale_out','reversal')
      GROUP BY business_account_id, product_id
     HAVING SUM(quantity) <> 0`,
    [invoiceId, 'Invoice ' + invoiceNo + ' ' + why, userId]
  );
}

exports.deliver = async ({ id, accountIds, user }) => {
  const client = await db.pool.connect();
  try {
    await client.query('BEGIN');
    const r = await client.query(
      `SELECT id, business_account_id, invoice_no, status, delivered_at
         FROM invoices WHERE id=$1 AND business_account_id=ANY($2) FOR UPDATE`, [id, accountIds]);
    if (!r.rows.length) throw ApiError.notFound('Invoice not found');
    const inv = r.rows[0];
    if (inv.status !== 'issued') {
      throw ApiError.conflict('Only a Confirmed invoice can be marked as delivered');
    }
    if (inv.delivered_at) throw ApiError.conflict('This invoice is already marked as delivered');
    await issueStock(client, id, Number(inv.business_account_id), inv.invoice_no, user.id);
    await client.query('UPDATE invoices SET delivered_at=NOW(), delivered_by=$2 WHERE id=$1', [id, user.id]);
    await client.query('COMMIT');
    return exports.getById({ id, accountIds, user });
  } catch (error) {
    await client.query('ROLLBACK');
    throw stockError(error);
  } finally {
    client.release();
  }
};

exports.undeliver = async ({ id, accountIds, user }) => {
  const client = await db.pool.connect();
  try {
    await client.query('BEGIN');
    const r = await client.query(
      `SELECT id, invoice_no, delivered_at FROM invoices
        WHERE id=$1 AND business_account_id=ANY($2) FOR UPDATE`, [id, accountIds]);
    if (!r.rows.length) throw ApiError.notFound('Invoice not found');
    if (!r.rows[0].delivered_at) throw ApiError.conflict('This invoice is not marked as delivered');
    await reverseStock(client, id, r.rows[0].invoice_no, user.id, 'delivery undone');
    await client.query('UPDATE invoices SET delivered_at=NULL, delivered_by=NULL WHERE id=$1', [id]);
    await client.query('COMMIT');
    return exports.getById({ id, accountIds, user });
  } catch (error) {
    await client.query('ROLLBACK');
    throw error;
  } finally {
    client.release();
  }
};

exports.remove = async ({ id, accountIds, userId }) => {
  const client = await db.pool.connect();

  try {
    await client.query('BEGIN');

    const existing = await client.query(
      `SELECT
          i.id,
          i.invoice_no,
          CASE WHEN i.sequence_id IS NULL
               THEN i.id = (SELECT MAX(x.id) FROM invoices x
                             WHERE x.business_account_id = i.business_account_id)
               ELSE i.seq_no = s.last_number END AS is_latest
         FROM invoices i
         LEFT JOIN document_sequences s ON s.id = i.sequence_id
        WHERE i.id=$1
          AND i.business_account_id=ANY($2)
        FOR UPDATE OF i`,
      [id, accountIds]
    );

    if (!existing.rows.length) {
      throw ApiError.notFound('Invoice not found');
    }

    if (!existing.rows[0].is_latest) {
      throw ApiError.conflict(
        `Only the latest invoice can be deleted. Set ${existing.rows[0].invoice_no} to Cancelled instead.`
      );
    }

    const pids = await client.query(
      `SELECT payment_id
         FROM payment_allocations
        WHERE invoice_id=$1`,
      [id]
    );

    await client.query(
      'DELETE FROM payment_allocations WHERE invoice_id=$1',
      [id]
    );

    const ids = pids.rows.map(r => r.payment_id);

    if (ids.length) {
      await client.query(
        `DELETE FROM payments p
          WHERE p.id = ANY($1)
            AND NOT EXISTS (
              SELECT 1
                FROM payment_allocations a
               WHERE a.payment_id = p.id
            )`,
        [ids]
      );
    }

    await client.query(
      'SELECT delete_latest_invoice($1,$2,$3)',
      [id, userId, 'Deleted from Invoices screen']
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
        String(error.message || 'Invoice cannot be deleted')
      );
    }

    throw error;
  } finally {
    client.release();
  }
};