const db = require('../../config/db');
const ApiError = require('../../utils/ApiError');
const hasOwn = (object, key) =>
  Object.prototype.hasOwnProperty.call(object, key);
const validateDate = (value) => {
  if (
    typeof value !== 'string' ||
    !/^\d{4}-\d{2}-\d{2}$/.test(value)
  ) {
    throw ApiError.badRequest('Order date must be in YYYY-MM-DD format');
  }
  const date = new Date(`${value}T00:00:00.000Z`);
  if (
    Number.isNaN(date.getTime()) ||
    date.toISOString().slice(0, 10) !== value
  ) {
    throw ApiError.badRequest('Invalid order date');
  }
  return value;
};
const getFiscalYear = (dateValue) => {
  const value = validateDate(dateValue);
  const [year, month] = value.split('-').map(Number);
  return month >= 4
    ? `${year}-${String(year + 1).slice(-2)}`
    : `${year - 1}-${String(year).slice(-2)}`;
};
const ORDER_STATUSES = [
  'open', 'quoted', 'invoiced', 'cancelled',
  'new', 'confirmed', 'production', 'quality_check',
  'ready_for_delivery', 'delivered',
];
const validateStatus = (value, fallback) => {
  if (value == null || value === '') return fallback;
  if (!ORDER_STATUSES.includes(value)) {
    throw ApiError.badRequest('Invalid Sales Order status');
  }
  return value;
};
const optionalDate = (value) => {
  if (value == null || value === '') return null;
  return validateDate(value);
};
const validateItems = (items) => {
  if (!Array.isArray(items) || items.length === 0) {
    throw ApiError.badRequest(
      'At least one Sales Order item is required'
    );
  }
  for (const [index, item] of items.entries()) {
    if (!item.description || !String(item.description).trim()) {
      throw ApiError.badRequest(
        `Item ${index + 1}: description is required`
      );
    }
    if (
      !Number.isFinite(Number(item.quantity)) ||
      Number(item.quantity) <= 0
    ) {
      throw ApiError.badRequest(
        `Item ${index + 1}: quantity must be greater than zero`
      );
    }
    if (
      !Number.isFinite(Number(item.rate)) ||
      Number(item.rate) < 0
    ) {
      throw ApiError.badRequest(
        `Item ${index + 1}: rate must be zero or greater`
      );
    }
    const gstRate = item.gstRate == null ? 0 : Number(item.gstRate);
    if (
      !Number.isFinite(gstRate) ||
      gstRate < 0 ||
      gstRate > 100
    ) {
      throw ApiError.badRequest(
        `Item ${index + 1}: GST rate must be between 0 and 100`
      );
    }
    if (
      item.productId != null &&
      item.productId !== '' &&
      (!Number.isInteger(Number(item.productId)) ||
        Number(item.productId) <= 0)
    ) {
      throw ApiError.badRequest(
        `Item ${index + 1}: invalid productId`
      );
    }
  }
};
// Creating needs ONE selected account (accountScope sets req.accountId; null = Overall = view only).
const requireAccount = (accountId) => {
  if (!Number.isInteger(accountId) || accountId <= 0) {
    throw ApiError.badRequest(
      'Select one account to create a Sales Order'
    );
  }
};
const insertItems = async (client, orderId, items) => {
  for (const [index, item] of items.entries()) {
    await client.query(
      `INSERT INTO sales_order_items (
          sales_order_id,
          line_no,
          product_id,
          description,
          hsn_code,
          color,
          quantity,
          unit,
          rate,
          gst_rate
        )
        VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)`,
      [
        orderId,
        index + 1,
        item.productId ? Number(item.productId) : null,
        String(item.description).trim(),
        item.hsnCode || null,
        item.color || null,
        Number(item.quantity),
        item.unit || 'Pc(s)',
        Number(item.rate),
        item.gstRate == null ? 0 : Number(item.gstRate),
      ]
    );
  }
};
const getOrderById = async (
  executor,
  id,
  { accountIds, user }
) => {
  const { rows } = await executor.query(
    `SELECT
        so.id,
        so.business_account_id AS "businessAccountId",
        so.order_no AS "orderNo",
        so.fiscal_year AS "fiscalYear",
        so.party_id AS "partyId",
        so.order_date AS "orderDate",
        so.status,
        so.notes,
        so.delivery_date AS "deliveryDate",
        pt.name AS "customerName",
        pt.address_line AS "customerAddress",
        pt.phone AS "customerPhone",
        pt.email AS "customerEmail",
        ba.code AS "account",
        ba.display_name AS "accountName", ba.id AS "businessAccountId",
        CASE WHEN $3::boolean
             THEN u.full_name
             ELSE NULL
        END AS "createdBy"
      FROM sales_orders so
      JOIN parties pt
        ON pt.id = so.party_id
      JOIN business_accounts ba
        ON ba.id = so.business_account_id
      LEFT JOIN users u
        ON u.id = so.created_by
      WHERE so.id = $1
        AND so.business_account_id = ANY($2::bigint[])
      LIMIT 1`,
    [id, accountIds, user.isOwner]
  );
  if (rows.length === 0) {
    throw ApiError.notFound('Sales Order not found');
  }
  const order = rows[0];
  if (!user?.isOwner) {
    delete order.createdBy;
  }
  const itemResult = await executor.query(
    `SELECT
        soi.id,
        soi.line_no AS "lineNo",
        soi.product_id AS "productId",
        soi.description,
        soi.hsn_code AS "hsnCode",
        soi.color,
        soi.quantity,
        soi.unit,
        soi.rate,
        soi.gst_rate AS "gstRate"
      FROM sales_order_items soi
      WHERE soi.sales_order_id = $1
      ORDER BY soi.line_no`,
    [id]
  );
  order.items = itemResult.rows;
  return order;
};
const getScopedOrderForUpdate = async (
  client,
  id,
  accountIds
) => {
  const result = await client.query(
    `SELECT
        id,
        business_account_id,
        party_id,
        order_date,
        fiscal_year,
        status,
        notes,
        delivery_date
      FROM sales_orders
      WHERE id = $1
        AND business_account_id = ANY($2::bigint[])
      FOR UPDATE`,
    [id, accountIds]
  );
  if (result.rows.length === 0) {
    throw ApiError.notFound('Sales Order not found');
  }
  return result.rows[0];
};
exports.list = async ({
  accountIds,
  user,
  search,
}) => {
  const { rows } = await db.query(
    `SELECT
        so.id,
        so.order_no AS "orderNo",
        so.fiscal_year AS "fiscalYear",
        so.order_date AS "orderDate",
        so.status,
        pt.name AS "customerName",
        ba.code AS "account",
        ba.display_name AS "accountName", ba.id AS "businessAccountId",
        CASE WHEN $3::boolean
             THEN u.full_name
             ELSE NULL
        END AS "createdBy"
      FROM sales_orders so
      JOIN parties pt
        ON pt.id = so.party_id
      JOIN business_accounts ba
        ON ba.id = so.business_account_id
      LEFT JOIN users u
        ON u.id = so.created_by
      WHERE so.business_account_id = ANY($1::bigint[])
        AND (
          $2::text IS NULL
          OR so.order_no ILIKE '%' || $2 || '%'
          OR pt.name ILIKE '%' || $2 || '%'
        )
      ORDER BY so.id DESC
      LIMIT 100`,
    [accountIds, search, user.isOwner]
  );
  if (!user?.isOwner) {
    rows.forEach(row => delete row.createdBy);
  }
  return rows;
};
exports.getById = async ({
  id,
  accountIds,
  user,
}) => {
  if (!Number.isInteger(Number(id)) || Number(id) <= 0) {
    throw ApiError.badRequest('Invalid Sales Order ID');
  }
  return getOrderById(db, Number(id), {
    accountIds,
    user,
  });
};
exports.create = async ({
  body,
  user,
  accountId,
  accountIds,
}) => {
  const businessAccountId = Number(accountId);
  const partyId = Number(body.partyId);
  const orderDate = validateDate(
    body.orderDate || new Date().toISOString().slice(0, 10)
  );
  const items = body.items;
  requireAccount(businessAccountId);
  if (!Number.isInteger(partyId) || partyId <= 0) {
    throw ApiError.badRequest(
      'A valid customer partyId is required'
    );
  }
  validateItems(items);
  const fiscalYear = getFiscalYear(orderDate);
  const client = await db.pool.connect();
  let inTransaction = false;
  try {
    await client.query('BEGIN');
    inTransaction = true;
    const partyResult = await client.query(
      `SELECT id
         FROM parties
        WHERE id = $1
          AND party_type = 'customer'
          AND is_active = TRUE`,
      [partyId]
    );
    if (partyResult.rows.length === 0) {
      throw ApiError.badRequest(
        'Customer does not exist, is inactive, or is not a customer'
      );
    }
    // Account-wise sequence: 3-argument database function.
    const sequenceResult = await client.query(
      `SELECT *
         FROM next_document_number($1, $2, $3)`,
      [businessAccountId, 'sales_order', fiscalYear]
    );
    if (sequenceResult.rows.length === 0) {
      throw new Error(
        'Sales Order number could not be generated'
      );
    }
    const sequence = sequenceResult.rows[0];
    const orderResult = await client.query(
      `INSERT INTO sales_orders (
          business_account_id,
          sequence_id,
          seq_no,
          order_no,
          fiscal_year,
          party_id,
          order_date,
          status,
          notes,
          created_by,
          delivery_date
        )
        VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11)
        RETURNING id`,
      [
        businessAccountId,
        sequence.out_sequence_id,
        sequence.out_seq_no,
        sequence.out_doc_no,
        fiscalYear,
        partyId,
        orderDate,
        validateStatus(body.status, 'new'),
        body.notes || null,
        user.id,
        optionalDate(body.deliveryDate),
      ]
    );
    const orderId = Number(orderResult.rows[0].id);
    await insertItems(client, orderId, items);
    await client.query('COMMIT');
    inTransaction = false;
    return await getOrderById(db, orderId, {
      accountIds,
      user,
    });
  } catch (error) {
    if (inTransaction) {
      await client.query('ROLLBACK');
    }
    throw error;
  } finally {
    client.release();
  }
};
exports.update = async ({
  id,
  body,
  user,
  accountIds,
}) => {
  const orderId = Number(id);
  if (!Number.isInteger(orderId) || orderId <= 0) {
    throw ApiError.badRequest('Invalid Sales Order ID');
  }
  const client = await db.pool.connect();
  let inTransaction = false;
  try {
    await client.query('BEGIN');
    inTransaction = true;
    const existing = await getScopedOrderForUpdate(
      client,
      orderId,
      accountIds
    );
    const partyId = hasOwn(body, 'partyId')
      ? Number(body.partyId)
      : Number(existing.party_id);
    if (!Number.isInteger(partyId) || partyId <= 0) {
      throw ApiError.badRequest(
        'A valid customer partyId is required'
      );
    }
    const orderDate = hasOwn(body, 'orderDate')
      ? validateDate(body.orderDate)
      : String(existing.order_date).slice(0, 10);
    if (getFiscalYear(orderDate) !== existing.fiscal_year) {
      throw ApiError.badRequest(
        'Order date cannot be changed to a different financial year'
      );
    }
    const items = hasOwn(body, 'items') ? body.items : null;
    if (items !== null) {
      validateItems(items);
    }
    const partyResult = await client.query(
      `SELECT id
         FROM parties
        WHERE id = $1
          AND party_type = 'customer'
          AND is_active = TRUE`,
      [partyId]
    );
    if (partyResult.rows.length === 0) {
      throw ApiError.badRequest(
        'Customer does not exist, is inactive, or is not a customer'
      );
    }
    // Cancelling a Sales Order: its quotations / invoices must be cancelled first,
    // and nothing that already received money may be cancelled (use Returns).
    const newStatus = hasOwn(body, 'status')
      ? validateStatus(body.status, existing.status)
      : existing.status;
    if (newStatus === 'cancelled' && existing.status !== 'cancelled') {
      const paid = await client.query(
        `SELECT
           (SELECT COALESCE(SUM(p.amount),0) FROM payments p
              JOIN quotations q ON q.id = p.quotation_id
             WHERE q.sales_order_id = $1 AND p.status = 'success')
         + (SELECT COALESCE(SUM(pa.amount),0) FROM payment_allocations pa
              JOIN payments p ON p.id = pa.payment_id
              JOIN invoices i ON i.id = pa.invoice_id
             WHERE i.sales_order_id = $1 AND p.status = 'success') AS paid`,
        [existing.id]
      );
      if (Number(paid.rows[0].paid) > 0) {
        throw ApiError.badRequest(
          `Rs. ${Number(paid.rows[0].paid).toFixed(2)} is already paid on its quotation / invoice, so this Sales Order cannot be cancelled. Use the Returns module to return / refund it.`
        );
      }
      const open = await client.query(
        `SELECT
           (SELECT COUNT(*) FROM quotations WHERE sales_order_id = $1 AND status <> 'cancelled') AS q,
           (SELECT COUNT(*) FROM invoices   WHERE sales_order_id = $1 AND status <> 'cancelled') AS i`,
        [existing.id]
      );
      if (Number(open.rows[0].q) + Number(open.rows[0].i) > 0) {
        throw ApiError.badRequest(
          'Cancel (or delete) the quotation / invoice made from this Sales Order first, then cancel the Sales Order.'
        );
      }
    }
    await client.query(
      `UPDATE sales_orders
          SET party_id = $1,
              order_date = $2,
              notes = $3,
              status = $6,
              delivery_date = $7,
              updated_at = NOW()
        WHERE id = $4
          AND business_account_id = ANY($5::bigint[])`,
      [
        partyId,
        orderDate,
        hasOwn(body, 'notes')
          ? body.notes || null
          : existing.notes,
        orderId,
        accountIds,
        hasOwn(body, 'status')
          ? validateStatus(body.status, existing.status)
          : existing.status,
        hasOwn(body, 'deliveryDate')
          ? optionalDate(body.deliveryDate)
          : existing.delivery_date,
      ]
    );
    if (items !== null) {
      await client.query(
        'DELETE FROM sales_order_items WHERE sales_order_id = $1',
        [orderId]
      );
      await insertItems(client, orderId, items);
    }
    await client.query('COMMIT');
    inTransaction = false;
    return await getOrderById(db, orderId, {
      accountIds,
      user,
    });
  } catch (error) {
    if (inTransaction) {
      await client.query('ROLLBACK');
    }
    throw error;
  } finally {
    client.release();
  }
};
exports.remove = async ({
  id,
  accountIds,
}) => {
  const orderId = Number(id);
  if (!Number.isInteger(orderId) || orderId <= 0) {
    throw ApiError.badRequest('Invalid Sales Order ID');
  }
  const client = await db.pool.connect();
  let inTransaction = false;
  try {
    await client.query('BEGIN');
    inTransaction = true;
    await getScopedOrderForUpdate(
      client,
      orderId,
      accountIds
    );
    const linkedResult = await client.query(
      `SELECT
          EXISTS (
            SELECT 1
              FROM quotations
             WHERE sales_order_id = $1
          ) AS "hasQuotation",
          EXISTS (
            SELECT 1
              FROM invoices
             WHERE sales_order_id = $1
          ) AS "hasInvoice"`,
      [orderId]
    );
    const links = linkedResult.rows[0];
    if (links.hasQuotation || links.hasInvoice) {
      const linkedDocuments = [];
      if (links.hasQuotation) {
        linkedDocuments.push('quotation');
      }
      if (links.hasInvoice) {
        linkedDocuments.push('invoice');
      }
      throw ApiError.badRequest(
        `Cannot delete this Sales Order because it is linked to an existing ${linkedDocuments.join(' and ')}.`
      );
    }
    await client.query(
      `DELETE FROM sales_orders
        WHERE id = $1
          AND business_account_id = ANY($2::bigint[])`,
      [orderId, accountIds]
    );
    await client.query('COMMIT');
    inTransaction = false;
    return {
      id: orderId,
      message: 'Sales Order deleted successfully',
    };
  } catch (error) {
    if (inTransaction) {
      await client.query('ROLLBACK');
    }
    throw error;
  } finally {
    client.release();
  }
};
