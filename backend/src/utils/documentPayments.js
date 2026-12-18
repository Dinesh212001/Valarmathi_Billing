
// Shared by Quotations and Invoices.
//
// Amount paid entered on the bill form becomes a row in the payments
// table. Always call these functions inside the transaction that
// saves the corresponding bill.
//
// Invoice:
//   Creates a payments row and payment_allocations row.
//
// Quotation:
//   Creates a payments row with is_advance = TRUE and quotation_id.
//
// amountPaid is the TOTAL paid on that bill so far.
// When it is higher than the amount already recorded,
// only the difference is added as a new receipt.
//
// Lowering it is refused. Reverse a payment from the Payments page.

const ApiError = require('./ApiError');

const METHODS = [
  'cash',
  'upi',
  'card',
  'bank_transfer',
  'cheque',
  'razorpay',
];

function fiscalYear(date) {
  const d = new Date(`${date}T00:00:00`);
  const year = d.getFullYear();
  const start = d.getMonth() >= 3 ? year : year - 1;

  return `${start}-${String(start + 1).slice(-2)}`;
}

function today() {
  const d = new Date();

  return (
    `${d.getFullYear()}-` +
    `${String(d.getMonth() + 1).padStart(2, '0')}-` +
    `${String(d.getDate()).padStart(2, '0')}`
  );
}

function money(value) {
  const n = Number(value);

  return Number.isFinite(n)
    ? Math.round(n * 100) / 100
    : 0;
}

function normaliseMethod(value) {
  const method = String(value || 'cash')
    .trim()
    .toLowerCase()
    .replace(/[\s-]+/g, '_');

  if (!METHODS.includes(method)) {
    throw ApiError.badRequest('Invalid payment method');
  }

  return method;
}

/**
 * Reads the payment fields from a request body.
 * All payment fields are optional.
 */
function readPaymentInput(data) {
  const amountPaid = money(data.amountPaid);

  if (amountPaid < 0) {
    throw ApiError.badRequest(
      'Amount paid cannot be negative'
    );
  }

  const paymentDate =
    data.paymentDate &&
    /^\d{4}-\d{2}-\d{2}$/.test(data.paymentDate)
      ? data.paymentDate
      : today();

  return {
    amountPaid,

    provided:
      data.amountPaid !== undefined &&
      data.amountPaid !== null &&
      data.amountPaid !== '',

    method:
      amountPaid > 0
        ? normaliseMethod(data.paymentMethod)
        : 'cash',

    reference: data.paymentReference
      ? String(data.paymentReference).trim() || null
      : null,

    paymentDate,
  };
}

/**
 * Validates the selected bank account.
 */
async function assertBankAccount(client, bankAccountId) {
  if (!bankAccountId) {
    return null;
  }

  if (!/^[0-9a-f-]{36}$/i.test(String(bankAccountId))) {
    throw ApiError.badRequest('Invalid bank account');
  }

  const result = await client.query(
    'SELECT id FROM public.bank_accounts WHERE id = $1',
    [bankAccountId]
  );

  if (!result.rows.length) {
    throw ApiError.badRequest('Bank account not found');
  }

  return bankAccountId;
}

/**
 * Creates a receipt payment.
 *
 * Uses:
 * next_document_number(account, document_type, financial_year)
 *
 * Accounts-only: no branch lookup, no branch_id.
 */
async function insertPayment(
  client,
  {
    accountId,
    partyId,
    input,
    bankAccountId,
    isAdvance,
    quotationId,
    userId,
    notes,
  },
  amount
) {
  const fy = fiscalYear(input.paymentDate);

  // Generate receipt number.
  const sequenceResult = await client.query(
    'SELECT * FROM next_document_number($1,$2,$3)',
    [accountId, 'receipt', fy]
  );

  const sequence = sequenceResult.rows[0];

  if (!sequence) {
    throw new Error(
      'Receipt number could not be generated'
    );
  }

  // Create payment for the selected business account.
  const result = await client.query(
    `INSERT INTO public.payments
      (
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
        quotation_id,
        bank_account_id,
        notes,
        created_by
      )
     VALUES
      (
        $1,$2,$3,$4,$5,$6,$7,$8,$9,$10,
        'success',$11,$12,$13,$14,$15
      )
     RETURNING id`,
    [
      accountId,
      sequence.out_sequence_id,
      sequence.out_seq_no,
      sequence.out_doc_no,
      fy,
      partyId,
      input.paymentDate,
      amount,
      input.method,
      isAdvance,
      input.reference,
      quotationId || null,
      bankAccountId || null,
      notes || null,
      userId,
    ]
  );

  return result.rows[0].id;
}

/**
 * Invoice:
 * Make the recorded payments equal input.amountPaid.
 */
async function syncInvoicePayment(
  client,
  {
    accountId,
    invoiceId,
    partyId,
    grandTotal,
    advance,
    status,
    bankAccountId,
    input,
    userId,
  }
) {
  const currentResult = await client.query(
    `SELECT COALESCE(SUM(pa.amount), 0) AS paid
       FROM public.payment_allocations pa
       JOIN public.payments p
         ON p.id = pa.payment_id
      WHERE pa.invoice_id = $1
        AND p.status = 'success'`,
    [invoiceId]
  );

  const current = money(currentResult.rows[0].paid);

  // Leave existing payments unchanged if amountPaid was not supplied.
  if (!input.provided) {
    return;
  }

  const delta = money(input.amountPaid - current);

  if (delta < 0) {
    throw ApiError.badRequest(
      `Rs. ${current.toFixed(2)} is already recorded as paid. ` +
      'To reduce it, reverse the payment in the Payments page.'
    );
  }

  if (delta === 0) {
    return;
  }

  if (status !== 'issued') {
    throw ApiError.badRequest(
      'Issue the invoice (not Draft / Cancelled) before recording a payment'
    );
  }

  const payable = money(grandTotal - advance);

  if (input.amountPaid > payable + 0.005) {
    throw ApiError.badRequest(
      `Amount paid (Rs. ${input.amountPaid.toFixed(2)}) ` +
      `is more than the invoice balance (Rs. ${payable.toFixed(2)})`
    );
  }

  const invoiceResult = await client.query(
    'SELECT invoice_no FROM public.invoices WHERE id = $1',
    [invoiceId]
  );

  const paymentId = await insertPayment(
    client,
    {
      accountId,
      partyId,
      input,
      bankAccountId,
      isAdvance: false,
      userId,
      notes: `Invoice ${invoiceResult.rows[0]?.invoice_no || invoiceId}`,
    },
    delta
  );

  // Allocate the newly created payment to its invoice.
  await client.query(
    `INSERT INTO public.payment_allocations
      (payment_id, invoice_id, amount)
     VALUES ($1,$2,$3)`,
    [
      paymentId,
      invoiceId,
      delta,
    ]
  );
}

/**
 * Quotation:
 * Records an advance payment against a quotation.
 */
async function syncQuotationAdvance(
  client,
  {
    accountId,
    quotationId,
    partyId,
    grandTotal,
    status,
    bankAccountId,
    input,
    userId,
  }
) {
  const currentResult = await client.query(
    `SELECT COALESCE(SUM(amount), 0) AS paid
       FROM public.payments
      WHERE quotation_id = $1
        AND status = 'success'`,
    [quotationId]
  );

  const current = money(currentResult.rows[0].paid);

  if (!input.provided) {
    return;
  }

  const delta = money(input.amountPaid - current);

  if (delta < 0) {
    throw ApiError.badRequest(
      `Rs. ${current.toFixed(2)} is already recorded as paid. ` +
      'To reduce it, reverse the payment in the Payments page.'
    );
  }

  if (delta === 0) {
    return;
  }

  if (status && status !== 'issued') {
    throw ApiError.badRequest(
      'Confirm the quotation (not Draft / Cancelled) before recording a payment'
    );
  }

  if (input.amountPaid > money(grandTotal) + 0.005) {
    throw ApiError.badRequest(
      'Amount paid is more than the quotation total'
    );
  }

  const quotationResult = await client.query(
    'SELECT quotation_no FROM public.quotations WHERE id = $1',
    [quotationId]
  );

  await insertPayment(
    client,
    {
      accountId,
      partyId,
      input,
      bankAccountId,
      isAdvance: true,
      quotationId,
      userId,
      notes:
        `Quotation ${quotationResult.rows[0]?.quotation_no || quotationId}`,
    },
    delta
  );

  await client.query(
    'UPDATE public.quotations SET advance_amount = $2 WHERE id = $1',
    [
      quotationId,
      input.amountPaid,
    ]
  );
}

module.exports = {
  readPaymentInput,
  assertBankAccount,
  syncInvoicePayment,
  syncQuotationAdvance,
  money,
};
