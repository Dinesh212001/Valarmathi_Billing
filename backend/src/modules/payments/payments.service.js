const db = require("../../config/db");
const crypto = require("crypto");

const makeError = (message, statusCode = 400) => {
  const error = new Error(message);
  error.statusCode = statusCode;
  return error;
};

const getFiscalYear = (dateValue) => {
  const date = new Date(dateValue);
  const year = date.getUTCFullYear();
  const month = date.getUTCMonth() + 1;

  return month >= 4
    ? `${year}-${String(year + 1).slice(-2)}`
    : `${year - 1}-${String(year).slice(-2)}`;
};

const makeReceiptNo = (dateValue) => {
  const date = new Date(dateValue);
  const datePart = [
    date.getUTCFullYear(),
    String(date.getUTCMonth() + 1).padStart(2, "0"),
    String(date.getUTCDate()).padStart(2, "0"),
  ].join("");

  return `REC-${datePart}-${crypto.randomBytes(3).toString("hex").toUpperCase()}`;
};

const checkAccountIds = (accountIds) => {
  const ids = (Array.isArray(accountIds) ? accountIds : [accountIds])
    .map(Number)
    .filter((id) => Number.isSafeInteger(id) && id > 0);

  if (!ids.length) {
    throw makeError("Business account access not found", 403);
  }

  return ids;
};

// PAYMENT - FETCH CUSTOMERS DIRECTLY FROM PARTIES TABLE
exports.listCustomers = async () => {
  const { rows } = await db.query(
    `SELECT
      id AS id,
      name,
      phone,
      email,
      address_line AS address,
      city,
      state,
      gstin,
      is_active AS "isActive"
   FROM parties
   WHERE party_type = 'customer'
     AND is_active = TRUE
   ORDER BY name ASC`,
  );

  return rows;
};

exports.list = async ({ businessAccountIds, search }) => {
  const ids = checkAccountIds(businessAccountIds);

  const { rows } = await db.query(
    `SELECT
        p.id,
        p.business_account_id AS "businessAccountId",
        p.receipt_no AS "receiptNo",
        p.fiscal_year AS "fiscalYear",
        p.party_id AS "partyId",
        p.payment_date AS "paymentDate",
        p.amount,
        p.method,
        p.status,
        p.is_advance AS "isAdvance",
        p.reference_no AS "referenceNo",
        p.notes,
        pt.name AS "customerName",
        ba.display_name AS "account",

        i.id AS "invoiceId",
        i.invoice_no AS "invoiceNo",
        COALESCE(i.subtotal, 0) AS "invoiceSubtotal",
        COALESCE(i.cgst_amount, 0) AS "cgstAmount",
        COALESCE(i.sgst_amount, 0) AS "sgstAmount",
        COALESCE(i.igst_amount, 0) AS "igstAmount",
        COALESCE(i.additional_rent, 0) AS "additionalRent",
        COALESCE(i.grand_total, 0) AS "invoiceTotal",
COALESCE(
  (
    SELECT SUM(pa2.amount)
    FROM payment_allocations pa2
    JOIN payments p2 ON p2.id = pa2.payment_id
    WHERE pa2.invoice_id = i.id
      AND p2.status = 'success'
      AND p2.deleted_at IS NULL
  ), 0
) AS "paidAmount"

     FROM payments p
     JOIN parties pt ON pt.id = p.party_id
     JOIN business_accounts ba ON ba.id = p.business_account_id
     LEFT JOIN payment_allocations pa ON pa.payment_id = p.id
     LEFT JOIN invoices i ON i.id = pa.invoice_id

     WHERE p.business_account_id = ANY($1::bigint[])
  AND p.deleted_at IS NULL
       AND (
          $2::text IS NULL
          OR p.receipt_no ILIKE '%' || $2 || '%'
          OR pt.name ILIKE '%' || $2 || '%'
          OR i.invoice_no ILIKE '%' || $2 || '%'
       )

     ORDER BY p.id ASC
     LIMIT 100`,
    [ids, search || null],
  );

  return rows;
};

exports.getById = async ({ businessAccountIds, id }) => {
  const ids = checkAccountIds(businessAccountIds);

  const { rows } = await db.query(
    `SELECT
        p.id,
        p.business_account_id AS "businessAccountId",
        p.receipt_no AS "receiptNo",
        p.fiscal_year AS "fiscalYear",
        p.party_id AS "partyId",
        p.payment_date AS "paymentDate",
        p.amount,
        p.method,
        p.status,
        p.is_advance AS "isAdvance",
        p.reference_no AS "referenceNo",
        p.notes,
        pt.name AS "customerName",
        ba.display_name AS "account",

        i.id AS "invoiceId",
        i.invoice_no AS "invoiceNo",
        COALESCE(i.subtotal, 0) AS "invoiceSubtotal",
        COALESCE(i.cgst_amount, 0) AS "cgstAmount",
        COALESCE(i.sgst_amount, 0) AS "sgstAmount",
        COALESCE(i.igst_amount, 0) AS "igstAmount",
        COALESCE(i.additional_rent, 0) AS "additionalRent",
        COALESCE(i.grand_total, 0) AS "invoiceTotal",

        COALESCE(
          (
            SELECT SUM(pa2.amount)
            FROM payment_allocations pa2
            JOIN payments p2 ON p2.id = pa2.payment_id
            WHERE pa2.invoice_id = i.id
              AND p2.status = 'success'
              AND p2.deleted_at IS NULL
          ), 0
        ) AS "paidAmount"

     FROM payments p
     JOIN parties pt ON pt.id = p.party_id
     JOIN business_accounts ba ON ba.id = p.business_account_id
     LEFT JOIN payment_allocations pa ON pa.payment_id = p.id
     LEFT JOIN invoices i ON i.id = pa.invoice_id

    WHERE p.id = $1
  AND p.business_account_id = ANY($2::bigint[])
  AND p.deleted_at IS NULL
     LIMIT 1`,
    [Number(id), ids],
  );

  if (!rows.length) {
    throw makeError("Payment not found", 404);
  }

  return rows[0];
};

exports.create = async ({ businessAccountIds, userId, data }) => {
  const ids = checkAccountIds(businessAccountIds);

  const {
    partyId,
    invoiceId,
    paymentDate,
    amount,
    method,
    status = "success",
    isAdvance = false,
    referenceNo = null,
    notes = null,
  } = data;

  if (!partyId || !paymentDate || !amount || !method) {
    throw makeError("Customer, date, amount and payment method are required");
  }

  if (!Number.isFinite(Number(amount)) || Number(amount) <= 0) {
    throw makeError("Payment amount must be greater than zero");
  }

  if (!isAdvance && !invoiceId) {
    throw makeError("Please select an invoice");
  }

  const accountId = ids[0];
  const paymentAmount = Number(amount);
  const client = await db.connect();

  try {
    await client.query("BEGIN");

    // 1. Validate and lock the invoice
    if (!isAdvance) {
      const invoiceResult = await client.query(
        `SELECT id, grand_total, advance_adjusted
          FROM invoices
         WHERE id = $1
           AND business_account_id = $2
           AND party_id = $3
           AND status = 'issued'
         FOR UPDATE`,
        [Number(invoiceId), accountId, Number(partyId)],
      );

      if (!invoiceResult.rows.length) {
        throw makeError("Invoice not found for this customer", 404);
      }

      // 2. Calculate already allocated amount
      const paidResult = await client.query(
        `SELECT COALESCE(SUM(pa.amount), 0) AS "paidAmount"
         FROM payment_allocations pa
         JOIN payments p ON p.id = pa.payment_id
         WHERE pa.invoice_id = $1
          AND p.status = 'success'
          AND p.deleted_at IS NULL`,
        [Number(invoiceId)],
      );

      const grandTotal = Number(invoiceResult.rows[0].grand_total);
      const advanceAdjusted = Number(
        invoiceResult.rows[0].advance_adjusted || 0,
      );
      const alreadyPaid = Number(paidResult.rows[0].paidAmount);
      const balance = grandTotal - advanceAdjusted - alreadyPaid;

      if (paymentAmount > balance + 0.001) {
        throw makeError(
          `Payment exceeds invoice balance. Remaining balance: ${balance.toFixed(2)}`,
        );
      }
    }

    // 3. Generate receipt number using account-wise sequence
    const fiscalYear = getFiscalYear(paymentDate);

    const sequenceResult = await client.query(
      `SELECT *
   FROM next_document_number($1, 'receipt', $2)`,
      [accountId, fiscalYear],
    );

    const {
      out_sequence_id: sequenceId,
      out_seq_no: seqNo,
      out_doc_no: receiptNo,
    } = sequenceResult.rows[0];

    // 4. Save payment
    const paymentResult = await client.query(
      `INSERT INTO payments (
         business_account_id,
         sequence_id,
         seq_no,
         receipt_no,
         fiscal_year,
         party_id,
         payment_date,
         amount,
         method,
         is_advance,
         status,
         reference_no,
         notes,
         created_by,
         created_at,
         updated_at
       )
       SELECT
  ba.id, $2, $3, $4, $5, pt.id, $6, $7, $8, $9, $10, $11, $12, $13,
  NOW(), NOW()
FROM business_accounts ba
JOIN parties pt ON pt.id = $14
WHERE ba.id = $1
         AND ba.is_active = TRUE
         AND pt.is_active = TRUE
       RETURNING *`,
      [
        accountId,
        sequenceId,
        seqNo,
        receiptNo,
        fiscalYear,
        paymentDate,
        paymentAmount,
        method,
        Boolean(isAdvance),
        status,
        referenceNo,
        notes,
        userId || null,
        Number(partyId),
      ],
    );

    if (!paymentResult.rows.length) {
      throw makeError("Business account or customer not found", 404);
    }

    const payment = paymentResult.rows[0];

    // 5. Link payment with invoice
    if (!isAdvance) {
      await client.query(
        `INSERT INTO payment_allocations (
           payment_id,
           invoice_id,
           amount
         )
         VALUES ($1, $2, $3)`,
        [payment.id, Number(invoiceId), paymentAmount],
      );
    }

    // 6. Commit both records
    await client.query("COMMIT");

    return payment;
  } catch (error) {
    await client.query("ROLLBACK");
    throw error;
  } finally {
    client.release();
  }
};

exports.update = async ({ businessAccountIds, id, data }) => {
  const ids = checkAccountIds(businessAccountIds);
  const client = await db.connect();

  try {
    await client.query("BEGIN");

    // 1. Lock existing payment
    const paymentResult = await client.query(
      `SELECT *
       FROM payments
       WHERE id = $1
         AND business_account_id = ANY($2::bigint[])
         AND deleted_at IS NULL
       FOR UPDATE`,
      [Number(id), ids],
    );

    if (!paymentResult.rows.length) {
      throw makeError("Payment not found", 404);
    }

    const existing = paymentResult.rows[0];

    const partyId = Number(data.partyId ?? existing.party_id);
    const paymentDate = data.paymentDate ?? existing.payment_date;
    const amount = Number(data.amount ?? existing.amount);
    const method = data.method ?? existing.method;
    const status = data.status ?? existing.status;
    const isAdvance = Boolean(data.isAdvance ?? existing.is_advance);
    const referenceNo = data.referenceNo ?? existing.reference_no;
    const notes = data.notes ?? existing.notes;
    const invoiceId = data.invoiceId;

    if (!partyId || !paymentDate || !method) {
      throw makeError("Customer, date and payment method are required");
    }

    if (!Number.isFinite(amount) || amount <= 0) {
      throw makeError("Payment amount must be greater than zero");
    }

    // 2. Validate invoice and available balance
    if (!isAdvance) {
      if (!invoiceId) {
        throw makeError("Please select an invoice");
      }

      const invoiceResult = await client.query(
        `SELECT id, grand_total, advance_adjusted
 FROM invoices
         WHERE id = $1
           AND business_account_id = $2
           AND party_id = $3
           AND status = 'issued'
         FOR UPDATE`,
        [Number(invoiceId), existing.business_account_id, partyId],
      );

      if (!invoiceResult.rows.length) {
        throw makeError("Invoice not found for this customer", 404);
      }

      const paidResult = await client.query(
        `SELECT COALESCE(SUM(pa.amount), 0) AS "paidAmount"
         FROM payment_allocations pa
         JOIN payments p ON p.id = pa.payment_id
         WHERE pa.invoice_id = $1
          AND p.id <> $2
          AND p.status = 'success'
          AND p.deleted_at IS NULL`,
        [Number(invoiceId), Number(id)],
      );

      const grandTotal = Number(invoiceResult.rows[0].grand_total);
      const advanceAdjusted = Number(
        invoiceResult.rows[0].advance_adjusted || 0,
      );
      const alreadyPaid = Number(paidResult.rows[0].paidAmount);
      const balance = grandTotal - advanceAdjusted - alreadyPaid;

      if (amount > balance + 0.001) {
        throw makeError(
          `Payment exceeds invoice balance. Remaining balance: ${balance.toFixed(2)}`,
        );
      }
    }

    // 3. Update payment record
    const updatedResult = await client.query(
      `UPDATE payments
       SET party_id = $1,
           payment_date = $2,
           amount = $3,
           method = $4,
           status = $5,
           is_advance = $6,
           reference_no = $7,
           notes = $8,
           updated_at = NOW()
       WHERE id = $9
       RETURNING *`,
      [
        partyId,
        paymentDate,
        amount,
        method,
        status,
        isAdvance,
        referenceNo,
        notes,
        Number(id),
      ],
    );

    // 4. Replace old invoice allocation
    await client.query(
      `DELETE FROM payment_allocations
       WHERE payment_id = $1`,
      [Number(id)],
    );

    if (!isAdvance) {
      await client.query(
        `INSERT INTO payment_allocations (
           payment_id,
           invoice_id,
           amount
         )
         VALUES ($1, $2, $3)`,
        [Number(id), Number(invoiceId), amount],
      );
    }

    await client.query("COMMIT");

    return updatedResult.rows[0];
  } catch (error) {
    await client.query("ROLLBACK");
    throw error;
  } finally {
    client.release();
  }
};

exports.remove = async ({ businessAccountIds, id, userId }) => {
  const ids = checkAccountIds(businessAccountIds);
  const client = await db.connect();

  try {
    await client.query("BEGIN");

    // 1. Lock only an active payment
    const paymentResult = await client.query(
      `SELECT *
       FROM payments
       WHERE id = $1
         AND business_account_id = ANY($2::bigint[])
         AND deleted_at IS NULL
       FOR UPDATE`,
      [Number(id), ids],
    );

    if (!paymentResult.rows.length) {
      throw makeError("Payment not found", 404);
    }

    const payment = paymentResult.rows[0];

    // 2. Save deleted payment snapshot for audit
    await client.query(
      `INSERT INTO deleted_documents (
         doc_type,
         doc_no,
         seq_no,
         business_account_id,
         snapshot,
         reason,
         deleted_by
       )
       VALUES ('payment', $1, $2, $3, $4::jsonb, $5, $6)`,
      [
        payment.receipt_no,
        payment.seq_no,
        payment.business_account_id,
        JSON.stringify(payment),
        "Payment soft deleted",
        userId || null,
      ],
    );

    // 3. Soft delete - preserve payment and allocation records
    await client.query(
      `UPDATE payments
       SET deleted_at = NOW(),
           updated_at = NOW()
       WHERE id = $1`,
      [payment.id],
    );

    // 4. Save audit history
    await client.query(
      `INSERT INTO audit_logs (
         user_id,
         business_account_id,
         action,
         entity_type,
         entity_id,
         old_data
       )
       VALUES ($1, $2, 'delete', 'payment', $3, $4::jsonb)`,
      [
        userId || null,
        payment.business_account_id,
        payment.id,
        JSON.stringify(payment),
      ],
    );

    await client.query("COMMIT");

    return {
      id: payment.id,
      deleted: true,
      receiptNo: payment.receipt_no,
      sequenceReused: false,
    };
  } catch (error) {
    await client.query("ROLLBACK");
    throw error;
  } finally {
    client.release();
  }
};

exports.listInvoices = async ({ businessAccountIds, partyId, search }) => {
  const ids = checkAccountIds(businessAccountIds);

  const { rows } = await db.query(
    `SELECT
        i.id AS "invoiceId",
        i.invoice_no AS "invoiceNo",
        i.invoice_date AS "invoiceDate",
        i.business_account_id AS "businessAccountId",
        i.party_id AS "partyId",
        pt.name AS "customerName",
        ba.display_name AS "businessAccount",
        i.subtotal,
        i.cgst_amount AS "cgstAmount",
        i.sgst_amount AS "sgstAmount",
        i.igst_amount AS "igstAmount",
        i.additional_rent AS "additionalRent",
        i.grand_total AS "grandTotal",
        COALESCE(i.advance_adjusted, 0) AS "advanceAdjusted",

        COALESCE(
          SUM(
            CASE
              WHEN p.status = 'success'
               AND p.deleted_at IS NULL
              THEN pa.amount
              ELSE 0
            END
          ), 0
        ) AS "paidAmount",

        i.grand_total
        - COALESCE(i.advance_adjusted, 0)
        - COALESCE(
            SUM(
              CASE
                WHEN p.status = 'success'
                 AND p.deleted_at IS NULL
                THEN pa.amount
                ELSE 0
              END
            ), 0
          ) AS balance

     FROM invoices i
     JOIN parties pt ON pt.id = i.party_id
     JOIN business_accounts ba ON ba.id = i.business_account_id
     LEFT JOIN payment_allocations pa ON pa.invoice_id = i.id
     LEFT JOIN payments p ON p.id = pa.payment_id

     WHERE i.business_account_id = ANY($1::bigint[])
       AND ($2::bigint IS NULL OR i.party_id = $2)
       AND i.status = 'issued'
       AND (
         $3::text IS NULL
         OR i.invoice_no ILIKE '%' || $3 || '%'
         OR pt.name ILIKE '%' || $3 || '%'
       )

     GROUP BY i.id, pt.name, ba.code, ba.display_name

     HAVING
       i.grand_total
       - COALESCE(i.advance_adjusted, 0)
       - COALESCE(
           SUM(
             CASE
               WHEN p.status = 'success'
                AND p.deleted_at IS NULL
               THEN pa.amount
               ELSE 0
             END
           ), 0
         ) > 0

     ORDER BY i.invoice_date DESC, i.id DESC
     LIMIT 100`,
    [ids, partyId ? Number(partyId) : null, search || null],
  );

  return rows;
};
// ============================================================
// DASHBOARD - LIST ALL ISSUED INVOICES
// Includes Paid, Partially Paid and Unpaid invoices
// ============================================================

exports.listDashboardInvoices = async ({ businessAccountIds, search }) => {
  const ids = checkAccountIds(businessAccountIds);

  const { rows } = await db.query(
    `SELECT
        i.id AS "invoiceId",
        i.invoice_no AS "invoiceNo",
        i.invoice_date AS "invoiceDate",
        i.business_account_id AS "businessAccountId",
        i.party_id AS "partyId",

        pt.name AS "customerName",
        ba.display_name AS "businessAccount",

        COALESCE(i.subtotal, 0) AS subtotal,
        COALESCE(i.cgst_amount, 0) AS "cgstAmount",
        COALESCE(i.sgst_amount, 0) AS "sgstAmount",
        COALESCE(i.igst_amount, 0) AS "igstAmount",
        COALESCE(i.additional_rent, 0) AS "additionalRent",
        COALESCE(i.grand_total, 0) AS "grandTotal",
        COALESCE(i.advance_adjusted, 0) AS "advanceAdjusted",

        COALESCE(v.paid_amount, 0) AS "paidAmount",
        COALESCE(v.balance_due, i.grand_total - i.advance_adjusted)
          AS balance

     FROM invoices i
     JOIN parties pt ON pt.id = i.party_id
     JOIN business_accounts ba ON ba.id = i.business_account_id

     LEFT JOIN v_invoice_balance v ON v.invoice_id = i.id

     WHERE i.business_account_id = ANY($1::bigint[])
       AND i.status = 'issued'
       AND (
         $2::text IS NULL
         OR i.invoice_no ILIKE '%' || $2 || '%'
         OR pt.name ILIKE '%' || $2 || '%'
       )

     ORDER BY i.invoice_date DESC, i.id DESC
     LIMIT 100`,
    [ids, search || null],
  );

  return rows;
};

